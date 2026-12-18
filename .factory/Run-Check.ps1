#requires -Version 7.0
param([Parameter(Mandatory)][string]$RequestPath, [switch]$Execute)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
Import-Module (Join-Path $PSScriptRoot 'Engine.psm1') -Force
$request = Get-Content -Raw -LiteralPath $RequestPath | ConvertFrom-Json
if ($Execute) {
    # No check code runs until this wrapper is assigned to a kill-on-close job.
    $barrier = [Diagnostics.Stopwatch]::StartNew()
    while (-not (Test-Path -LiteralPath "$RequestPath.assigned")) {
        if ($barrier.Elapsed.TotalSeconds -gt 10 -or -not (Test-FactoryOwner $request.workerOwner)) { exit 1 }
        Start-Sleep -Milliseconds 25
    }
    $info = [Diagnostics.ProcessStartInfo]::new($request.executable)
    $info.UseShellExecute = $false; $info.CreateNoWindow = $true
    $info.WorkingDirectory = $request.directory
    $info.RedirectStandardOutput = $true; $info.RedirectStandardError = $true
    foreach ($argument in $request.args) { $info.ArgumentList.Add($argument) }
    $native = [Diagnostics.Process]::Start($info)
    $copies = @($native.StandardOutput.BaseStream.CopyToAsync([Console]::OpenStandardOutput()), $native.StandardError.BaseStream.CopyToAsync([Console]::OpenStandardError()))
    $native.WaitForExit()
    [IO.File]::WriteAllText("$RequestPath.native-exited", 'exited')
    [Threading.Tasks.Task]::WaitAll([Threading.Tasks.Task[]]$copies)
    $code = $native.ExitCode
    $native.Dispose()
    exit $code
}
$result = [ordered]@{ status = 'RUNNING'; exitCode = $null; commandPid = $null; reason = $null; startedAtUtc = [DateTime]::UtcNow.ToString('o'); completedAtUtc = $null; durationMs = 0; stdoutLog = $request.stdoutLog; stderrLog = $request.stderrLog }
$process = [Diagnostics.Process]::new()
$timer = [Diagnostics.Stopwatch]::StartNew()
$streams = @()
$job = $null
try {
    if (-not $IsWindows) { throw 'This check worker requires Windows Job Objects; other operating systems are not supported yet.' }
    if ([IO.Path]::GetExtension($request.executable) -in @('.cmd', '.bat')) { throw 'Use a native executable (node, git, pwsh -File) instead of .cmd/.bat; batch argument quoting is not supported.' }
    Add-Type -TypeDefinition @"
using System;
using System.ComponentModel;
using System.Diagnostics;
using System.Runtime.InteropServices;
public sealed class FactoryJob : IDisposable {
    [StructLayout(LayoutKind.Sequential)] struct Basic {
        public long ProcessTime, JobTime; public uint Flags;
        public UIntPtr MinWorking, MaxWorking; public uint ActiveProcesses;
        public UIntPtr Affinity; public uint Priority, Scheduling;
    }
    [StructLayout(LayoutKind.Sequential)] struct Io {
        public ulong ReadOps, WriteOps, OtherOps, ReadBytes, WriteBytes, OtherBytes;
    }
    [StructLayout(LayoutKind.Sequential)] struct Extended {
        public Basic Limits; public Io Counters;
        public UIntPtr ProcessMemory, JobMemory, PeakProcessMemory, PeakJobMemory;
    }
    [DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)] static extern IntPtr CreateJobObject(IntPtr attributes, string name);
    [DllImport("kernel32.dll", SetLastError=true)] static extern bool SetInformationJobObject(IntPtr job, int kind, IntPtr value, uint size);
    [DllImport("kernel32.dll", SetLastError=true)] static extern bool AssignProcessToJobObject(IntPtr job, IntPtr process);
    [DllImport("kernel32.dll", SetLastError=true)] static extern bool QueryInformationJobObject(IntPtr job, int kind, IntPtr value, uint size, out uint returned);
    [DllImport("kernel32.dll", SetLastError=true)] static extern bool IsProcessInJob(IntPtr process, IntPtr job, out bool inside);
    [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr handle);
    IntPtr handle;
    public FactoryJob() {
        handle = CreateJobObject(IntPtr.Zero, null);
        if (handle == IntPtr.Zero) throw new Win32Exception();
        var limits = new Extended(); limits.Limits.Flags = 0x2000;
        int size = Marshal.SizeOf<Extended>(); var buffer = Marshal.AllocHGlobal(size);
        try {
            Marshal.StructureToPtr(limits, buffer, false);
            if (!SetInformationJobObject(handle, 9, buffer, (uint)size)) throw new Win32Exception();
        } catch { Dispose(); throw; } finally { Marshal.FreeHGlobal(buffer); }
    }
    public void Assign(Process process) { if (!AssignProcessToJobObject(handle, process.Handle)) throw new Win32Exception(); }
    public void StopDescendants(int wrapperId) {
        // The native check exited. Close descendant pipe holders, preserving the
        // wrapper until it has drained all remaining output and its exit code.
        int size = 8 + IntPtr.Size * 8192; var buffer = Marshal.AllocHGlobal(size);
        try {
            uint returned;
            if (!QueryInformationJobObject(handle, 3, buffer, (uint)size, out returned)) throw new Win32Exception();
            int count = Marshal.ReadInt32(buffer, 4);
            for (int index = 0; index < count; index++) {
                int id = checked((int)Marshal.ReadIntPtr(buffer, 8 + index * IntPtr.Size).ToInt64());
                if (id == wrapperId) continue;
                try {
                    using (var child = Process.GetProcessById(id)) {
                        bool inside;
                        // Validate membership using a live handle, never PID alone.
                        if (!IsProcessInJob(child.Handle, handle, out inside)) throw new Win32Exception();
                        if (inside && !child.HasExited) child.Kill();
                    }
                } catch (ArgumentException) { } catch (InvalidOperationException) { }
            }
        } finally { Marshal.FreeHGlobal(buffer); }
    }
    public void Dispose() { if (handle != IntPtr.Zero) { CloseHandle(handle); handle = IntPtr.Zero; } }
}
"@
    if (-not (Test-FactoryOwner $request.owner)) { $result.status = 'INTERRUPTED'; throw 'Verifier exited before the check started.' }
    $job = [FactoryJob]::new()
    $request | Add-Member -NotePropertyName workerOwner -NotePropertyValue @{ pid = $PID; startedAtUtc = (Get-Process -Id $PID).StartTime.ToUniversalTime().ToString('o') }
    Write-FactoryJson $RequestPath $request
    $info = [Diagnostics.ProcessStartInfo]::new((Get-Process -Id $PID).Path)
    $info.UseShellExecute = $false; $info.CreateNoWindow = $true
    $info.RedirectStandardOutput = $true; $info.RedirectStandardError = $true
    foreach ($argument in @('-NoProfile', '-File', $PSCommandPath, '-RequestPath', $RequestPath, '-Execute')) { $info.ArgumentList.Add($argument) }
    $process.StartInfo = $info
    [void]$process.Start()
    $job.Assign($process)
    [IO.File]::WriteAllText("$RequestPath.assigned", 'assigned')
    $deadlineTimer = [Diagnostics.Stopwatch]::StartNew()
    $result.commandPid = $process.Id
    $out = [IO.FileStream]::new($request.stdoutLog, [IO.FileMode]::Create, [IO.FileAccess]::Write, [IO.FileShare]::ReadWrite, 1, [IO.FileOptions]::Asynchronous)
    $err = [IO.FileStream]::new($request.stderrLog, [IO.FileMode]::Create, [IO.FileAccess]::Write, [IO.FileShare]::ReadWrite, 1, [IO.FileOptions]::Asynchronous)
    $streams = @($out, $err)
    $copies = @($process.StandardOutput.BaseStream.CopyToAsync($out), $process.StandardError.BaseStream.CopyToAsync($err))
    Write-FactoryJson $request.resultPath $result
    while (-not $process.WaitForExit(100)) {
        if (-not (Test-FactoryOwner $request.owner)) { $result.status = 'INTERRUPTED'; $result.reason = 'Verifier owner exited; command job terminated.'; break }
        if ($deadlineTimer.Elapsed.TotalSeconds -ge $request.timeoutSeconds) { $result.status = 'TIMED_OUT'; $result.reason = "Exceeded $($request.timeoutSeconds) seconds."; break }
        if (Test-Path -LiteralPath "$RequestPath.native-exited") { $job.StopDescendants($process.Id) }
    }
    if ($result.status -eq 'RUNNING') {
        $result.exitCode = $process.ExitCode
        $result.status = if ($process.ExitCode -eq 0) { 'PASS' } else { 'FAIL' }
    }
    # Close on success too: checks may not leave detached descendants running.
    $job.Dispose()
    if (-not $process.WaitForExit(5000)) { throw 'Command job did not exit after termination.' }
    if (-not [Threading.Tasks.Task]::WaitAll([Threading.Tasks.Task[]]$copies, 5000)) { throw 'Command output streams did not close.' }
} catch {
    if ($result.status -notin @('TIMED_OUT', 'INTERRUPTED')) { $result.status = 'BLOCKED' }
    $result.reason = $_.Exception.Message
} finally {
    if ($job) { $job.Dispose() }
    try { if ($process.Id -and -not $process.HasExited) { $process.Kill($true); [void]$process.WaitForExit(5000) } } catch {}
    foreach ($stream in $streams) { $stream.Dispose() }
    $process.Dispose()
    $result.durationMs = $timer.ElapsedMilliseconds
    $result.completedAtUtc = [DateTime]::UtcNow.ToString('o')
    Write-FactoryJson $request.resultPath $result
}
if ($result.status -eq 'PASS') { exit 0 }
exit 1
