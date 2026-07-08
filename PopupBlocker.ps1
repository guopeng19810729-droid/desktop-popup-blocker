param(
  [string]$RulesPath = (Join-Path $PSScriptRoot "rules.json"),
  [switch]$Restore,
  [switch]$List,
  [switch]$ApplyAllRules,
  [switch]$ShowSuspects
)

$ErrorActionPreference = "Stop"
$disableSuffix = ".disabled-by-codex"

function Test-IsAdmin {
  $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
  $principal = New-Object Security.Principal.WindowsPrincipal($identity)
  return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Write-Step {
  param([string]$Message)
  Write-Host ""
  Write-Host "== $Message ==" -ForegroundColor Cyan
}

function Resolve-RuleRoot {
  param([string]$Root)

  $expanded = [Environment]::ExpandEnvironmentVariables($Root)
  if ($expanded -match "[\*\?]") {
    return @(Get-Item -LiteralPath $expanded -ErrorAction SilentlyContinue) +
      @(Get-Item -Path $expanded -ErrorAction SilentlyContinue)
  }

  if (Test-Path -LiteralPath $expanded) {
    return @(Get-Item -LiteralPath $expanded)
  }

  return @()
}

function Test-UnderRoot {
  param(
    [string]$Path,
    [string]$Root
  )

  if ([string]::IsNullOrWhiteSpace($Path)) {
    return $false
  }

  $fullPath = [IO.Path]::GetFullPath($Path)
  $fullRoot = [IO.Path]::GetFullPath($Root).TrimEnd("\") + "\"
  return $fullPath.StartsWith($fullRoot, [StringComparison]::OrdinalIgnoreCase)
}

function Get-RuleRoots {
  param([object]$Rule)

  $roots = @()
  foreach ($root in @($rule.roots)) {
    $roots += @(Resolve-RuleRoot -Root $root)
  }

  return @($roots | Sort-Object FullName -Unique)
}

function Get-ActiveProcesses {
  Write-Step "Scanning active processes"
  Write-Host "This tool does not scan the whole disk and does not keep running in the background."

  return @(Get-CimInstance Win32_Process | Where-Object {
    -not [string]::IsNullOrWhiteSpace($_.ExecutablePath)
  })
}

function Get-MatchedRulesFromProcesses {
  param(
    [object[]]$Rules,
    [object[]]$Processes
  )

  $matched = @()
  foreach ($rule in $Rules) {
    $roots = @(Get-RuleRoots -Rule $rule)
    if ($roots.Count -eq 0) {
      continue
    }

    $processNames = @($rule.processNames) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
    $ruleProcesses = @()
    foreach ($process in $Processes) {
      if ($processNames -notcontains $process.Name) {
        continue
      }

      foreach ($root in $roots) {
        if (Test-UnderRoot -Path $process.ExecutablePath -Root $root.FullName) {
          $ruleProcesses += $process
          break
        }
      }
    }

    if ($ruleProcesses.Count -gt 0) {
      $matched += [PSCustomObject]@{
        Rule = $rule
        Roots = $roots
        Processes = @($ruleProcesses | Sort-Object ProcessId -Unique)
      }
    }
  }

  return $matched
}

function Show-SuspiciousProcesses {
  param(
    [object[]]$Processes,
    [object[]]$MatchedProcesses
  )

  $matchedIds = @($MatchedProcesses | ForEach-Object { $_.ProcessId })
  $patterns = @(
    "adservice",
    "ad_service",
    "advert",
    "advertise",
    "advertisement",
    "popup",
    "popwnd",
    "popwindow",
    "news",
    "promo",
    "promotion",
    "biz_center",
    "bizcenter"
  )
  $suspects = @()
  foreach ($process in $Processes) {
    if ($matchedIds -contains $process.ProcessId) {
      continue
    }

    $text = "$($process.Name) $($process.ExecutablePath)"
    foreach ($pattern in $patterns) {
      if ($text -match [regex]::Escape($pattern)) {
        $suspects += $process
        break
      }
    }
  }
  $suspects = @($suspects | Sort-Object Name, ProcessId)

  Write-Step "Unknown suspicious active processes"
  if ($suspects.Count -eq 0) {
    Write-Host "No unknown suspicious active process found by simple name/path hints."
    return
  }

  Write-Host "These processes only look suspicious by name or path. They were not changed."
  foreach ($process in $suspects) {
    Write-Host "- $($process.Name) / PID $($process.ProcessId)"
    Write-Host "  $($process.ExecutablePath)"
  }
}

function Stop-RuleProcesses {
  param(
    [object]$Rule,
    [object[]]$Roots,
    [object[]]$Processes
  )

  $processNames = @($Rule.processNames) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
  if ($processNames.Count -eq 0) {
    return
  }

  Write-Step "Stopping matched processes for $($Rule.name)"
  if ($Processes) {
    $processes = @($Processes)
  } else {
    $processes = @(Get-CimInstance Win32_Process | Where-Object { $processNames -contains $_.Name })
  }
  if (-not $processes) {
    Write-Host "No matched running process."
    return
  }

  foreach ($process in $processes) {
    $matchedRoot = $false
    foreach ($root in $Roots) {
      if (Test-UnderRoot -Path $process.ExecutablePath -Root $root.FullName) {
        $matchedRoot = $true
        break
      }
    }

    if (-not $matchedRoot) {
      Write-Host "Skipped process outside configured roots: $($process.Name) / PID $($process.ProcessId)"
      continue
    }

    try {
      Stop-Process -Id $process.ProcessId -Force -ErrorAction Stop
      Write-Host "Stopped: $($process.Name) / PID $($process.ProcessId)"
    } catch {
      Write-Host "Failed to stop: $($process.Name) / PID $($process.ProcessId) - $($_.Exception.Message)" -ForegroundColor Yellow
    }
  }
}

function Disable-Targets {
  param(
    [object]$Rule,
    [object[]]$Roots
  )

  $targets = @($Rule.targets) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
  if ($targets.Count -eq 0) {
    Write-Host "No target files configured."
    return
  }

  Write-Step "Disabling targets for $($Rule.name)"
  foreach ($root in $Roots) {
    Write-Host "Root: $($root.FullName)"
    foreach ($target in $targets) {
      $matches = @(Get-ChildItem -LiteralPath $root.FullName -Recurse -File -Filter $target -ErrorAction SilentlyContinue)
      $disabledMatches = @(Get-ChildItem -LiteralPath $root.FullName -Recurse -File -Filter "$target$disableSuffix" -ErrorAction SilentlyContinue)

      if ($matches.Count -eq 0 -and $disabledMatches.Count -eq 0) {
        Write-Host "Missing: $target"
        continue
      }

      foreach ($file in $matches) {
        $disabledPath = "$($file.FullName)$disableSuffix"
        if (Test-Path -LiteralPath $disabledPath) {
          Write-Host "Already has disabled copy, leaving original untouched: $($file.FullName)" -ForegroundColor Yellow
          continue
        }

        try {
          Rename-Item -LiteralPath $file.FullName -NewName "$($file.Name)$disableSuffix" -ErrorAction Stop
          Write-Host "Disabled: $($file.FullName)"
        } catch {
          Write-Host "Failed: $($file.FullName) - $($_.Exception.Message)" -ForegroundColor Yellow
        }
      }

      foreach ($disabled in $disabledMatches) {
        Write-Host "Already disabled: $($disabled.FullName)"
      }
    }
  }
}

function Restore-Targets {
  param(
    [object]$Rule,
    [object[]]$Roots
  )

  $targets = @($Rule.targets) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
  Write-Step "Restoring targets for $($Rule.name)"
  foreach ($root in $Roots) {
    Write-Host "Root: $($root.FullName)"
    foreach ($target in $targets) {
      $disabledMatches = @(Get-ChildItem -LiteralPath $root.FullName -Recurse -File -Filter "$target$disableSuffix" -ErrorAction SilentlyContinue)
      if ($disabledMatches.Count -eq 0) {
        Write-Host "No disabled file found: $target"
        continue
      }

      foreach ($disabled in $disabledMatches) {
        $restorePath = Join-Path $disabled.DirectoryName $target
        if (Test-Path -LiteralPath $restorePath) {
          Write-Host "Cannot restore because original name exists: $restorePath" -ForegroundColor Yellow
          continue
        }

        try {
          Rename-Item -LiteralPath $disabled.FullName -NewName $target -ErrorAction Stop
          Write-Host "Restored: $restorePath"
        } catch {
          Write-Host "Failed to restore: $($disabled.FullName) - $($_.Exception.Message)" -ForegroundColor Yellow
        }
      }
    }
  }
}

if (-not (Test-Path -LiteralPath $RulesPath)) {
  Write-Host "Rules file not found: $RulesPath" -ForegroundColor Red
  exit 1
}

$config = Get-Content -LiteralPath $RulesPath -Raw -Encoding UTF8 | ConvertFrom-Json
$rules = @($config.rules) | Where-Object { $_.enabled -eq $true }

Write-Host "Popup Blocker"
Write-Host "Rules: $RulesPath"
Write-Host "Mode: $(if ($Restore) { 'Restore' } elseif ($List) { 'List' } elseif ($ApplyAllRules) { 'Apply all configured rules' } elseif ($ShowSuspects) { 'Active process scan with diagnostics' } else { 'Active process scan' })"

if ((-not $List) -and (-not (Test-IsAdmin))) {
  Write-Host "Administrator permission is required. Please run Run-As-Admin.bat." -ForegroundColor Yellow
  exit 1
}

if ((-not $Restore) -and (-not $List) -and (-not $ApplyAllRules)) {
  $activeProcesses = @(Get-ActiveProcesses)
  $matches = @(Get-MatchedRulesFromProcesses -Rules $rules -Processes $activeProcesses)
  $matchedProcesses = @($matches | ForEach-Object { $_.Processes })

  if ($matches.Count -eq 0) {
    Write-Host "No active process matched a configured popup/ad rule."
    if ($ShowSuspects) {
      Show-SuspiciousProcesses -Processes $activeProcesses -MatchedProcesses @()
    } else {
      Write-Host "Unknown processes were not listed. For diagnostics, run:"
      Write-Host ".\PopupBlocker.ps1 -ShowSuspects"
    }
    Write-Host ""
    Write-Host "Done."
    exit 0
  }

  foreach ($match in $matches) {
    Write-Step $match.Rule.name
    if ($match.Rule.description) {
      Write-Host $match.Rule.description
    }

    Write-Host "Matched active process:"
    foreach ($process in $match.Processes) {
      Write-Host "- $($process.Name) / PID $($process.ProcessId)"
      Write-Host "  $($process.ExecutablePath)"
    }

    Stop-RuleProcesses -Rule $match.Rule -Roots $match.Roots -Processes $match.Processes
    Disable-Targets -Rule $match.Rule -Roots $match.Roots
  }

  if ($ShowSuspects) {
    Show-SuspiciousProcesses -Processes $activeProcesses -MatchedProcesses $matchedProcesses
  }
  Write-Host ""
  Write-Host "Done."
  exit 0
}

foreach ($rule in $rules) {
  Write-Step $rule.name
  if ($rule.description) {
    Write-Host $rule.description
  }

  $roots = @(Get-RuleRoots -Rule $rule)
  if ($roots.Count -eq 0) {
    Write-Host "No configured root path exists on this computer."
    continue
  }

  if ($List) {
    foreach ($root in $roots) {
      Write-Host "Found root: $($root.FullName)"
    }
    continue
  }

  if ($Restore) {
    Restore-Targets -Rule $rule -Roots $roots
  } else {
    Stop-RuleProcesses -Rule $rule -Roots $roots
    Disable-Targets -Rule $rule -Roots $roots
  }
}

Write-Host ""
Write-Host "Done."
