# PowerShell 7 / Godot 4.8. Test selection is shared with tools/test.py.
[CmdletBinding()]
param(
    [string]$Godot = 'Godot_v4.8-stable_win64_console.exe',
    [switch]$Graphics,
    [switch]$SkipImport,
    [string]$DamageLog,
    [string[]]$Suite,
    [string[]]$Group,
    [switch]$List,
    [ValidateRange(1,100000)][int]$Runs = 60,
    [int]$Seed = 20261222,
    [string]$CurveCsv
)
$ErrorActionPreference = 'Stop'
$base = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$plan = Get-Content -LiteralPath "$PSScriptRoot/test_suites.json" -Encoding UTF8 -Raw | ConvertFrom-Json
if (-not $plan.peers -or -not $plan.traces) { throw 'Peers and BossTrace need test cases in test_suites.json.' }
$groups = [ordered]@{}
foreach ($entry in $plan.groups.PSObject.Properties) { $groups[$entry.Name] = $entry.Value }
$gpuOnly = $plan.graphics.required
$graphical = $gpuOnly + $plan.graphics.optional

# Prefer a check's scene when present, otherwise run its standalone script.
$suites = @{ Peers = $null }
foreach ($entry in $plan.special.PSObject.Properties) { $suites[$entry.Name] = $entry.Value }
$peers = @($plan.peers | ForEach-Object { "coop/$($_.check)Check.gd" })
foreach ($file in Get-ChildItem -LiteralPath "$base/tests" -Recurse -Filter '*Check*' -File) {
    if ($file.Extension -notin '.gd','.tscn' -or $file.BaseName -cnotmatch 'Checks?$') { continue }
    $path = [IO.Path]::GetRelativePath("$base/tests", $file.FullName).Replace('\','/')
    if ($path -in $peers) { continue }
    if ($file.Extension -eq '.gd' -and [IO.File]::Exists([IO.Path]::ChangeExtension($file.FullName, '.tscn'))) { continue }
    $name = $file.BaseName -creplace 'Checks?$',''
    if ($suites.ContainsKey($name)) { throw "Duplicate test suite: $name" }
    $suites[$name] = $path
}
foreach ($path in $peers + @($suites.Values)) {
    if ($path -and -not [IO.File]::Exists("$base/tests/$path")) { throw "Missing test file: $path" }
}
$declared = @($groups.Values | ForEach-Object { $_ })
$diff = @(Compare-Object @($suites.Keys) $declared -CaseSensitive)
if ($diff.Count -or ($declared | Group-Object | Where-Object Count -gt 1) -or ($graphical | Where-Object { $_ -cnotin $declared })) {
    throw "Check suite names, group membership and graphics flags in test_suites.json: $($diff.InputObject -join ', ')"
}

if ($Suite -and $Group) { throw 'Choose either -Group or -Suite.' }
$curveOptions = $CurveCsv -or $PSBoundParameters.ContainsKey('Runs') -or $PSBoundParameters.ContainsKey('Seed')
if ($Suite) {
    $selected = @(($Suite -split ',').Trim() | Sort-Object -Unique)
} else {
    $requested = if ($Group) { ($Group -split ',').Trim() } elseif ($List) {
        $groups.Keys
    } elseif ($curveOptions -or $DamageLog) { 'Balance' } else { $plan.default }
    $selected = @(foreach ($key in $requested) {
        if (-not $groups.Contains($key)) { throw "Unknown group '$key'. Choose Core, Coop, AI or Balance." }
        $groups[$key] | Where-Object { $List -or $Graphics -or $_ -notin $gpuOnly }
    })
}
$unknown = @($selected | Where-Object { $_ -notin $declared -or (-not $Graphics -and -not $List -and $_ -in $gpuOnly) })
if (-not $selected -or $unknown.Count) { throw "Unknown or unavailable suite '$($unknown -join ', ')'. Use -List or -Graphics." }
if ($DamageLog -and 'Output' -notin $selected) { throw '-DamageLog requires Output.' }
if ($curveOptions -and 'Curve' -notin $selected) { throw 'Curve options require -Group Balance or -Suite Curve.' }
foreach ($key in $groups.Keys) {
    $members = @($groups[$key] | Where-Object { $_ -in $selected })
    if ($members.Count) { Write-Host ("{0} ({1})  {2}" -f $key,$members.Count,($members -join ', ')) }
}
if ($List) {
    Write-Host "Default: $($plan.default -join ' + '). Requires -Graphics: $($gpuOnly -join ', ')."
    return
}
function Resolve-CheckOutput([string]$Path) {
    if (-not $Path) { return '' }
    $full = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Path)
    if ([IO.Directory]::Exists($full)) { throw "Expected an output file, got a directory: $full" }
    # A new file can already alias another output through a linked directory.
    $root = [IO.Path]::GetPathRoot($full)
    $resolved = $root
    foreach ($part in $full.Substring($root.Length).Split([IO.Path]::DirectorySeparatorChar)) {
        $resolved = [IO.Path]::Combine($resolved,$part)
        if ([IO.Directory]::Exists($resolved) -or [IO.File]::Exists($resolved)) {
            $entry = Get-Item -LiteralPath $resolved -Force
            if ($entry.LinkType -in 'SymbolicLink','Junction' -and $entry.ResolvedTarget) {
                $resolved = $entry.ResolvedTarget
            }
        }
    }
    return $resolved
}
function Test-OutputContains([string]$Parent, [string]$Child) {
    # Also handles identical names, case folding on Windows and separate drives.
    $relative = [IO.Path]::GetRelativePath($Parent,$Child)
    return -not [IO.Path]::IsPathRooted($relative) -and $relative.Split([IO.Path]::DirectorySeparatorChar)[0] -ne '..'
}
$CurveCsv = Resolve-CheckOutput $CurveCsv
$DamageLog = Resolve-CheckOutput $DamageLog
if ($CurveCsv -and $DamageLog -and
    ((Test-OutputContains $CurveCsv $DamageLog) -or (Test-OutputContains $DamageLog $CurveCsv))) {
    throw '-CurveCsv and -DamageLog require different files.'
}
foreach ($file in $CurveCsv,$DamageLog) {
    if ($file) { $null = [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($file)) }
}
$engine = (Get-Command $Godot -CommandType Application -TotalCount 1).Source
$tempRoot = (Resolve-Path -LiteralPath ([IO.Path]::GetTempPath())).Path
$tempPath = Join-Path $tempRoot ("Aegis-Check-" + [guid]::NewGuid().ToString('N'))
$null = [IO.Directory]::CreateDirectory($tempPath)
$paths = @('APPDATA','XDG_DATA_HOME','XDG_CONFIG_HOME','XDG_CACHE_HOME')
if ($IsMacOS) { $paths += 'HOME' }
$original = @{}
foreach ($key in $paths) { $original[$key] = [Environment]::GetEnvironmentVariable($key) }

function Invoke-FlightCheck {
    param([string]$Label, [string[]]$Flags, [string]$Finish)
    $log = Join-Path $tempPath "$Label.log"
    $stdout = Join-Path $tempPath "$Label.stdout"
    $userPath = [IO.Directory]::CreateDirectory("$tempPath/profile-$Label").FullName
    foreach ($key in $paths) { Set-Item -LiteralPath "Env:$key" -Value $userPath }
    if ($Label -eq 'Shutdown') { $Flags += @('--','restored-window') }
    $watch = [Diagnostics.Stopwatch]::StartNew()
    & $engine --path $base --log-file $log @Flags *> $stdout
    $code = $LASTEXITCODE
    Write-Verbose ("{0} {1:F2}s" -f $Label, $watch.Elapsed.TotalSeconds)
    # Count rows in the Godot log once, checking both streams for diagnostics.
    $console = @(Get-Content -LiteralPath $stdout -Encoding UTF8)
    if (-not (Test-Path -LiteralPath $log -PathType Leaf)) {
        $console | Select-Object -Last 8 | Write-Host
        throw "$Label did not produce a Godot log (exit $code)"
    }
    $lines = @(Get-Content -LiteralPath $log -Encoding UTF8)
    $problem = 'ERROR:|WARNING:|SCRIPT ERROR|^Fail:| failures:? [1-9][0-9]*$'
    $messages = $lines + $console
    if ($code -ne 0 -or -not $lines.Count -or ($messages -cmatch $problem) -or ($Finish -and @($lines -cmatch $Finish).Count -ne 1)) {
        $messages | Select-String -CaseSensitive -Pattern $problem -Context 0,1 | Select-Object -First 4 | ForEach-Object {
            Write-Host $_.Line
            $_.Context.PostContext | Where-Object { $_ -match '^\s*at:' } | Write-Host
        }
        $lines | Select-Object -Last 8 | Write-Host
        throw "$Label did not finish cleanly (exit $code, expected $Finish)"
    }
    $lines | Where-Object { $_ -match ' checks:? |^Frame |^Mixer|^Pilot range:|^Range |^CURVE ' } | Write-Host
    return ,$lines
}

function Invoke-CountedCheck {
    param([string]$Name, [string]$Label, [string[]]$Flags)
    $pattern = '^' + [regex]::Escape($Name) + ' checks:? ([1-9][0-9]*) failures:? 0$'
    $lines = Invoke-FlightCheck -Label $Label -Flags $Flags -Finish $pattern
    return [int]([regex]::Match(($lines -cmatch $pattern)[0], $pattern)).Groups[1].Value
}

function Publish-CheckOutput([string]$Source, [string]$Destination) {
    # The temporary profile and the output can live on different drives.
    # Complete any cross-volume copy before replacing the previous file.
    $folder = [IO.Path]::GetDirectoryName($Destination)
    $incoming = Join-Path $folder ('.aegis-' + [guid]::NewGuid().ToString('N') + '.tmp')
    try {
        [IO.File]::Move($Source, $incoming)
        [IO.File]::Move($incoming, $Destination, $true)
    } finally {
        [IO.File]::Delete($incoming)
    }
}

try {
    if (-not $SkipImport) {
        # Register the native peer before the first headless editor scan.
        $extensions = Join-Path $base '.godot/extension_list.cfg'
        if (-not (Test-Path -LiteralPath $extensions)) {
            $null = [IO.Directory]::CreateDirectory((Split-Path -Parent $extensions))
            [IO.File]::WriteAllText($extensions, "res://addons/webrtc_native/webrtc_native.gdextension" + [char]10)
        }
        $null = Invoke-FlightCheck -Label 'Import' -Flags @('--headless','--import')
    }
    $total = 0
    $count = 0
    foreach ($case in $declared) {
        if ($case -notin $selected -or $case -in 'Session','Peers','BossTrace','Curve') { continue }
        $flags = if ($Graphics -and $case -in $graphical) { $plan.graphics.flags } else { '--headless' }
        $flags = @($flags)
        if ($case -eq 'Signal' -and $Graphics) { $flags += @('--max-fps','120') }
        $limit = if ($case -eq 'Render') { '9000' } else { '3000' }
        $flags += @('--quit-after',$limit)
        if ($suites[$case].EndsWith('.gd')) { $flags += '--script' }
        $flags += "res://tests/$($suites[$case])"
        $total += Invoke-CountedCheck -Name $case -Label $case -Flags $flags
        $count++
    }
    if ('Session' -in $selected) {
        # Only the explicit checkpoint folder survives the process restart.
        $checkpoint = [IO.Directory]::CreateDirectory("$tempPath/session").FullName
        foreach ($part in 'save','load') {
            $flags = @('--headless','--quit-after','500',"res://tests/$($suites.Session)",'--',"part=$part","folder=$checkpoint")
            $total += Invoke-CountedCheck -Name 'Session' -Label "Session-$part" -Flags $flags
        }
        $count++
    }
    if ('Peers' -in $selected) {
        foreach ($peer in $plan.peers) {
            $label = $peer.check
            $flags = @('--headless','--max-fps','120','--quit-after','5000','--script',"res://tests/coop/$($peer.check)Check.gd")
            if ($peer.arg) {
                $flags += @('--',$peer.arg)
                $label += '-' + $peer.arg
            }
            $null = Invoke-FlightCheck -Label $label -Flags $flags -Finish '^PASS .+'
        }
        Write-Host "$($plan.peers.Count) LAN and WebRTC checks passed."
        $count++
    }
    if ('BossTrace' -in $selected) {
        foreach ($trace in $plan.traces) {
            $flags = @('--headless','--quit-after','60',"res://tests/$($suites.BossTrace)",'--',$trace.arg)
            $lines = Invoke-FlightCheck -Label "BossTrace-$($trace.arg)" -Flags $flags -Finish '^Boss trace failures: 0$'
            $rows = @($lines -cmatch "^$($trace.marker),").Count
            if ($rows -ne $trace.rows) { throw "Expected $($trace.rows) $($trace.marker) rows, got $rows." }
            Write-Host "$rows $($trace.marker) combat traces verified."
        }
        $count++
    }
    if ('Curve' -in $selected) {
        $csv = Join-Path $tempPath 'curve.csv'
        $flags = @('--headless','--script',"res://tests/$($suites.Curve)",'--',"runs=$Runs","seed=$Seed","out=$csv")
        $null = Invoke-FlightCheck -Label 'Curve' -Flags $flags -Finish '^CURVE complete .+'
        if (([IO.File]::ReadLines($csv) | Measure-Object).Count -ne 1+15*$Runs) { throw 'Incomplete curve data.' }
        if ($CurveCsv) { Publish-CheckOutput $csv $CurveCsv }
        $count++
    }
    if ($DamageLog) { Publish-CheckOutput "$tempPath/Output.log" $DamageLog }
    if ($total) { Write-Host "$total checks passed in $count suites." }
    else { Write-Host "$count suites passed." }
} finally {
    foreach ($key in $paths) { Set-Item -LiteralPath "Env:$key" -Value $original[$key] }
    if (Test-Path -LiteralPath $tempPath) {
        $resolved = (Resolve-Path -LiteralPath $tempPath).Path
        if ($resolved -eq $tempPath -and (Split-Path $resolved -Parent) -eq $tempRoot.TrimEnd('\','/') -and
            (Split-Path $resolved -Leaf) -match '^Aegis-Check-[a-f0-9]{32}$') {
            Remove-Item -LiteralPath $resolved -Recurse -Force
        }
    }
}
