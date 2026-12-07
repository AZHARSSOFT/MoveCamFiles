# Capture start time
$startTime = Get-Date

$location = "G:\MIJIA_RECORD_VIDEO\"
$destinationRoot = "E:\SriniC\Home-Cam\Tulip-B504\"
$maxConcurrentTransfers = 8

if (-not (Test-Path -Path $location -PathType Container)) {
    Write-Error "Source folder does not exist: $location"
    exit 1
}

if (-not (Test-Path -Path $destinationRoot -PathType Container)) {
    Write-Error "Destination folder does not exist: $destinationRoot"
    exit 1
}

$cryptedFolders = @()
try {
    $cryptedFolders = Get-ChildItem -Path $location -Directory -ErrorAction Stop
}
catch {
    Write-Error "Could not list source folder '$location': $($_.Exception.Message)"
    exit 1
}

$monthNames = @("Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec")
$foldersToMove = New-Object 'System.Collections.Generic.List[object]'
foreach ($folder in $cryptedFolders) {
    if ($folder.Name -match '^(?<Year>\d{4})(?<Month>0[1-9]|1[0-2])\d{4}$') {
        $folderYear = $matches.Year
        $folderMonth = [int]$matches.Month
        $yearDestination = Join-Path -Path $destinationRoot -ChildPath "Y-$folderYear"
        $destMonth = "$($monthNames[$folderMonth - 1])-$folderYear"
        $null = $foldersToMove.Add([pscustomobject]@{
            Folder           = $folder
            YearDestination  = $yearDestination
            MonthDestination = Join-Path -Path $yearDestination -ChildPath $destMonth
        })
    }
}

function Measure-SourceReadSpeed {
    param(
        [System.Collections.IEnumerable]$Files,
        [long]$MaximumBytes = 268435456,
        [int]$MaximumSeconds = 20
    )

    $buffer = New-Object byte[] 1048576
    $bytesReadTotal = [long]0
    $readFailures = New-Object 'System.Collections.Generic.List[object]'
    $timer = [System.Diagnostics.Stopwatch]::StartNew()

    foreach ($file in $Files) {
        if ($bytesReadTotal -ge $MaximumBytes -or $timer.Elapsed.TotalSeconds -ge $MaximumSeconds) {
            break
        }

        $stream = $null
        try {
            $stream = [System.IO.File]::Open(
                $file.SourcePath,
                [System.IO.FileMode]::Open,
                [System.IO.FileAccess]::Read,
                [System.IO.FileShare]::Read
            )

            while ($bytesReadTotal -lt $MaximumBytes -and $timer.Elapsed.TotalSeconds -lt $MaximumSeconds) {
                $bytesToRead = [int][Math]::Min($buffer.Length, ($MaximumBytes - $bytesReadTotal))
                $bytesRead = $stream.Read($buffer, 0, $bytesToRead)
                if ($bytesRead -eq 0) {
                    break
                }
                $bytesReadTotal += $bytesRead
            }
        }
        catch {
            $null = $readFailures.Add([pscustomobject]@{
                Path   = $file.SourcePath
                Reason = $_.Exception.Message
            })
        }
        finally {
            if ($null -ne $stream) {
                $stream.Dispose()
            }
        }
    }

    $timer.Stop()
    [pscustomobject]@{
        BytesRead      = $bytesReadTotal
        ElapsedSeconds = $timer.Elapsed.TotalSeconds
        BytesPerSecond = if ($timer.Elapsed.TotalSeconds -gt 0) {
            $bytesReadTotal / $timer.Elapsed.TotalSeconds
        }
        else {
            0
        }
        ReadFailures    = $readFailures
    }
}

$moveFileScript = {
    param(
        [string]$SourcePath,
        [string]$TargetPath,
        [long]$FileSize
    )

    try {
        if (Test-Path -LiteralPath $TargetPath) {
            return [pscustomobject]@{
                Status     = "Conflict"
                SourcePath = $SourcePath
                TargetPath = $TargetPath
                Size       = $FileSize
                Reason     = "Destination file already exists; skipped"
            }
        }

        $targetDirectory = [System.IO.Path]::GetDirectoryName($TargetPath)
        [void][System.IO.Directory]::CreateDirectory($targetDirectory)

        if (Test-Path -LiteralPath $TargetPath) {
            return [pscustomobject]@{
                Status     = "Conflict"
                SourcePath = $SourcePath
                TargetPath = $TargetPath
                Size       = $FileSize
                Reason     = "Destination file already exists; skipped"
            }
        }

        Move-Item -LiteralPath $SourcePath -Destination $TargetPath -ErrorAction Stop | Out-Null
        [pscustomobject]@{
            Status     = "Moved"
            SourcePath = $SourcePath
            TargetPath = $TargetPath
            Size       = $FileSize
            Reason     = $null
        }
    }
    catch {
        [pscustomobject]@{
            Status     = "Failed"
            SourcePath = $SourcePath
            TargetPath = $TargetPath
            Size       = $FileSize
            Reason     = $_.Exception.Message
        }
    }
}

$notMoved = New-Object 'System.Collections.Generic.List[object]'
$movePlans = New-Object 'System.Collections.Generic.List[object]'
$speedSampleFiles = New-Object 'System.Collections.Generic.List[object]'
$totalBytesToMove = [long]0

foreach ($move in $foldersToMove) {
    $folder = $move.Folder
    $sourceLocation = Join-Path -Path $location -ChildPath $folder.Name
    $targetFolder = Join-Path -Path $move.MonthDestination -ChildPath $folder.Name
    $plannedFiles = New-Object 'System.Collections.Generic.List[object]'
    $skipFolder = $false

    if ((Test-Path -LiteralPath $targetFolder) -and
        -not (Test-Path -LiteralPath $targetFolder -PathType Container)) {
        $reason = "Destination path exists and is not a folder"
        $null = $notMoved.Add([pscustomobject]@{ Path = $sourceLocation; Reason = $reason })
        $skipFolder = $true
    }
    else {
        try {
            $sourceFiles = Get-ChildItem -LiteralPath $sourceLocation -File -Recurse -Force -ErrorAction Stop
        }
        catch {
            Write-Error "Could not scan source folder '$sourceLocation': $($_.Exception.Message)"
            exit 1
        }

        foreach ($sourceFile in $sourceFiles) {
            $relativePath = $sourceFile.FullName.Substring($sourceLocation.Length + 1)
            $targetFile = Join-Path -Path $targetFolder -ChildPath $relativePath

            if (Test-Path -LiteralPath $targetFile) {
                $reason = "Destination file already exists; skipped"
                $null = $notMoved.Add([pscustomobject]@{ Path = $sourceFile.FullName; Reason = $reason })
                continue
            }

            $filePlan = [pscustomobject]@{
                SourcePath = $sourceFile.FullName
                TargetPath = $targetFile
                Size       = [long]$sourceFile.Length
            }
            $null = $plannedFiles.Add($filePlan)
            $null = $speedSampleFiles.Add($filePlan)
            $totalBytesToMove += $filePlan.Size
        }
    }

    $null = $movePlans.Add([pscustomobject]@{
        Folder           = $folder
        YearDestination  = $move.YearDestination
        MonthDestination = $move.MonthDestination
        SourceLocation   = $sourceLocation
        TargetFolder     = $targetFolder
        Files            = $plannedFiles
        SkipFolder       = $skipFolder
    })
}

if ($totalBytesToMove -gt 0) {
    $readSpeed = Measure-SourceReadSpeed -Files $speedSampleFiles
    foreach ($failure in $readSpeed.ReadFailures) {
        Write-Warning "Could not read speed-sample data from '$($failure.Path)': $($failure.Reason). The transfer will still be attempted."
    }

    if ($readSpeed.BytesPerSecond -gt 0) {
        $initialEta = [System.TimeSpan]::FromSeconds($totalBytesToMove / $readSpeed.BytesPerSecond)
        Write-Host ("Read-only card/reader sample: {0:N2} MB/s from {1:N1} MB (sample files are read again during transfer). Initial read-based ETA: about {2:N0}h {3:N0}m; live ETA will refine this." -f `
            ($readSpeed.BytesPerSecond / 1MB), ($readSpeed.BytesRead / 1MB), [Math]::Floor($initialEta.TotalHours), $initialEta.Minutes)
    }
    else {
        Write-Warning "No readable sample data was available; continuing without an initial speed estimate."
    }
}
else {
    Write-Host "No new file data to transfer; no speed estimate is available."
}

$transferTimer = [System.Diagnostics.Stopwatch]::StartNew()
$movedBytes = [long]0
$resolvedBytes = [long]0
$nextEtaUpdateSeconds = 15
$runspacePool = $null

if ($totalBytesToMove -gt 0) {
    try {
        $runspacePool = [System.Management.Automation.Runspaces.RunspaceFactory]::CreateRunspacePool(
            1,
            $maxConcurrentTransfers
        )
        $runspacePool.Open()
    }
    catch {
        if ($null -ne $runspacePool) {
            $runspacePool.Dispose()
        }
        Write-Error "Could not initialize parallel file transfers: $($_.Exception.Message)"
        exit 1
    }

    Write-Host "Using up to $maxConcurrentTransfers parallel file-transfer workers."
}

try {
foreach ($plan in $movePlans) {
    if ($plan.SkipFolder) {
        continue
    }

    $planResolvedBytes = [long]0
    try {
        if (-not (Test-Path -LiteralPath $plan.YearDestination -PathType Container)) {
            $yearName = Split-Path -Path $plan.YearDestination -Leaf
            New-Item -Path $destinationRoot -Name $yearName -ItemType "directory" -ErrorAction Stop | Out-Null
        }

        if (-not (Test-Path -LiteralPath $plan.MonthDestination -PathType Container)) {
            $monthName = Split-Path -Path $plan.MonthDestination -Leaf
            New-Item -Path $plan.YearDestination -Name $monthName -ItemType "directory" -ErrorAction Stop | Out-Null
        }

        if (Test-Path -LiteralPath $plan.TargetFolder) {
            if (-not (Test-Path -LiteralPath $plan.TargetFolder -PathType Container)) {
                $reason = "Destination path exists and is not a folder"
                Write-Warning "Cannot resume '$($plan.SourceLocation)': '$($plan.TargetFolder)' is not a folder."
                $null = $notMoved.Add([pscustomobject]@{ Path = $plan.SourceLocation; Reason = $reason })
                continue
            }
            Write-Host "Resuming '$($plan.SourceLocation)' into existing folder '$($plan.TargetFolder)'."
        }
        else {
            New-Item -Path $plan.MonthDestination -Name $plan.Folder.Name -ItemType "directory" -ErrorAction Stop | Out-Null
        }

        $activeMoves = New-Object 'System.Collections.Generic.List[object]'
        $nextFileIndex = 0
        while ($nextFileIndex -lt $plan.Files.Count -or $activeMoves.Count -gt 0) {
            while ($nextFileIndex -lt $plan.Files.Count -and
                $activeMoves.Count -lt $maxConcurrentTransfers) {
                $filePlan = $plan.Files[$nextFileIndex]
                $powerShell = $null
                try {
                    $powerShell = [System.Management.Automation.PowerShell]::Create()
                    $powerShell.RunspacePool = $runspacePool
                    $null = $powerShell.AddScript($moveFileScript.ToString()).
                        AddArgument($filePlan.SourcePath).
                        AddArgument($filePlan.TargetPath).
                        AddArgument($filePlan.Size)
                    $asyncResult = $powerShell.BeginInvoke()
                    $null = $activeMoves.Add([pscustomobject]@{
                        PowerShell = $powerShell
                        AsyncResult = $asyncResult
                        FilePlan    = $filePlan
                    })
                }
                catch {
                    if ($null -ne $powerShell) {
                        $powerShell.Dispose()
                    }
                    $reason = $_.Exception.Message
                    Write-Warning "Could not start transfer for '$($filePlan.SourcePath)': $reason"
                    $null = $notMoved.Add([pscustomobject]@{ Path = $filePlan.SourcePath; Reason = $reason })
                    $resolvedBytes += $filePlan.Size
                    $planResolvedBytes += $filePlan.Size
                }
                $nextFileIndex++
            }

            $completedAny = $false
            for ($i = $activeMoves.Count - 1; $i -ge 0; $i--) {
                $activeMove = $activeMoves[$i]
                if (-not $activeMove.AsyncResult.IsCompleted) {
                    continue
                }

                $completedAny = $true
                $transferResult = $null
                try {
                    $results = @($activeMove.PowerShell.EndInvoke($activeMove.AsyncResult))
                    $transferResult = $results |
                        Where-Object { $null -ne $_.PSObject.Properties["Status"] } |
                        Select-Object -First 1
                    if ($null -eq $transferResult) {
                        throw "Parallel worker returned no transfer result."
                    }
                }
                catch {
                    $transferResult = [pscustomobject]@{
                        Status     = "Failed"
                        SourcePath = $activeMove.FilePlan.SourcePath
                        TargetPath = $activeMove.FilePlan.TargetPath
                        Size       = $activeMove.FilePlan.Size
                        Reason     = $_.Exception.Message
                    }
                }
                finally {
                    $activeMove.PowerShell.Dispose()
                }
                $activeMoves.RemoveAt($i)

                $fileBytes = $activeMove.FilePlan.Size
                if ($transferResult.Status -eq "Moved") {
                    $movedBytes += $fileBytes
                    $resolvedBytes += $fileBytes
                    $planResolvedBytes += $fileBytes
                }
                else {
                    $reason = $transferResult.Reason
                    if ($transferResult.Status -eq "Conflict") {
                        Write-Warning "Skipping '$($transferResult.SourcePath)': '$($transferResult.TargetPath)' already exists."
                    }
                    else {
                        Write-Warning "Failed to move '$($transferResult.SourcePath)' to '$($transferResult.TargetPath)': $reason"
                    }
                    $null = $notMoved.Add([pscustomobject]@{
                        Path   = $transferResult.SourcePath
                        Reason = $reason
                    })
                    $resolvedBytes += $fileBytes
                    $planResolvedBytes += $fileBytes
                }

                if ($totalBytesToMove -gt 0 -and $transferTimer.Elapsed.TotalSeconds -ge $nextEtaUpdateSeconds) {
                    $actualSpeed = $movedBytes / $transferTimer.Elapsed.TotalSeconds
                    $remainingBytes = [long]($totalBytesToMove - $resolvedBytes)
                    if ($remainingBytes -lt 0) {
                        $remainingBytes = [long]0
                    }
                    if ($actualSpeed -gt 0) {
                        $liveEta = [System.TimeSpan]::FromSeconds($remainingBytes / $actualSpeed)
                        $progressPercent = 100 * $resolvedBytes / $totalBytesToMove
                        Write-Host ("Progress: {0:N1}% | {1:N2} MB/s | ETA {2:N0}h {3:N0}m" -f `
                            $progressPercent, ($actualSpeed / 1MB), [Math]::Floor($liveEta.TotalHours), $liveEta.Minutes)
                    }
                    $nextEtaUpdateSeconds = $transferTimer.Elapsed.TotalSeconds + 15
                }
            }

            if (-not $completedAny -and $activeMoves.Count -gt 0) {
                Start-Sleep -Milliseconds 100
            }
        }

        $remainingFiles = @(Get-ChildItem -LiteralPath $plan.SourceLocation -File -Recurse -Force -ErrorAction Stop)
        if ($remainingFiles.Count -eq 0) {
            Remove-Item -LiteralPath $plan.SourceLocation -Force -ErrorAction Stop
            Write-Host "$($plan.SourceLocation) Completed Moving to $($plan.TargetFolder)"
        }
        else {
            Write-Host "Leaving '$($plan.SourceLocation)' because $($remainingFiles.Count) file(s) were not moved."
        }
    }
    catch {
        $reason = $_.Exception.Message
        Write-Warning "Failed to process '$($plan.SourceLocation)': $reason"
        $null = $notMoved.Add([pscustomobject]@{ Path = $plan.SourceLocation; Reason = $reason })
        $planBytes = [long](($plan.Files | Measure-Object -Property Size -Sum).Sum)
        $unresolvedBytes = [long]($planBytes - $planResolvedBytes)
        if ($unresolvedBytes -lt 0) {
            $unresolvedBytes = [long]0
        }
        $resolvedBytes += $unresolvedBytes
        $planResolvedBytes += $unresolvedBytes
    }
}
}
finally {
    if ($null -ne $runspacePool) {
        $runspacePool.Close()
        $runspacePool.Dispose()
    }
}

$transferTimer.Stop()
if ($movedBytes -gt 0 -and $transferTimer.Elapsed.TotalSeconds -gt 0) {
    $actualSpeed = $movedBytes / $transferTimer.Elapsed.TotalSeconds
    Write-Host ("Average transfer rate: {0:N2} MB/s" -f ($actualSpeed / 1MB))
}

if ($foldersToMove.Count -eq 0) {
    Write-Host "No camera folders matching YYYYMMDDHH were found."
}
elseif ($notMoved.Count -gt 0) {
    Write-Host "Paths not moved ($($notMoved.Count)):"
    foreach ($entry in $notMoved) {
        Write-Host " - $($entry.Path): $($entry.Reason)"
    }
}
else {
    Write-Host "All matching folders were moved successfully."
}

# Capture end time
$endTime = Get-Date
# Calculate elapsed time
$elapsed = $endTime - $startTime

Write-Host ("Move Started at " + $startTime.ToString("HH:mm:ss") +
            ", Completed at " + $endTime.ToString("HH:mm:ss") +
            ", Duration: " + $elapsed.ToString() +
            ", press Enter to stop debugging")
Read-Host
