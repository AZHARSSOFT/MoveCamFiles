# Capture start time
$startTime = Get-Date

$location = "G:\MIJIA_RECORD_VIDEO\"
$destinationRoot = "E:\SriniC\Home-Cam\Tulip-B504\"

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

$notMoved = New-Object 'System.Collections.Generic.List[object]'
foreach ($move in $foldersToMove) {
    $folder = $move.Folder
    $yearDestination = $move.YearDestination
    $monthDestination = $move.MonthDestination
    $sourceLocation = Join-Path -Path $location -ChildPath $folder.Name
    $targetFolder = Join-Path -Path $monthDestination -ChildPath $folder.Name

    try {
        if (-not (Test-Path -LiteralPath $yearDestination -PathType Container)) {
            $yearName = Split-Path -Path $yearDestination -Leaf
            New-Item -Path $destinationRoot -Name $yearName -ItemType "directory" -ErrorAction Stop | Out-Null
        }

        if (-not (Test-Path -LiteralPath $monthDestination -PathType Container)) {
            $monthName = Split-Path -Path $monthDestination -Leaf
            New-Item -Path $yearDestination -Name $monthName -ItemType "directory" -ErrorAction Stop | Out-Null
        }

        if (Test-Path -LiteralPath $targetFolder) {
            if (-not (Test-Path -LiteralPath $targetFolder -PathType Container)) {
                $reason = "Destination path exists and is not a folder"
                Write-Warning "Cannot resume '$sourceLocation': '$targetFolder' is not a folder."
                $null = $notMoved.Add([pscustomobject]@{ Path = $sourceLocation; Reason = $reason })
                continue
            }
            Write-Host "Resuming '$sourceLocation' into existing folder '$targetFolder'."
        }
        else {
            New-Item -Path $monthDestination -Name $folder.Name -ItemType "directory" -ErrorAction Stop | Out-Null
        }

        $sourceFiles = @(Get-ChildItem -LiteralPath $sourceLocation -File -Recurse -Force -ErrorAction Stop)
        foreach ($sourceFile in $sourceFiles) {
            $relativePath = $sourceFile.FullName.Substring($sourceLocation.Length + 1)
            $targetFile = Join-Path -Path $targetFolder -ChildPath $relativePath

            try {
                if (Test-Path -LiteralPath $targetFile) {
                    $reason = "Destination file already exists; skipped"
                    Write-Warning "Skipping '$($sourceFile.FullName)': '$targetFile' already exists."
                    $null = $notMoved.Add([pscustomobject]@{ Path = $sourceFile.FullName; Reason = $reason })
                    continue
                }

                $targetDirectory = Split-Path -Path $targetFile -Parent
                if (-not (Test-Path -LiteralPath $targetDirectory -PathType Container)) {
                    New-Item -Path $targetDirectory -ItemType "directory" -Force -ErrorAction Stop | Out-Null
                }

                Move-Item -LiteralPath $sourceFile.FullName -Destination $targetFile -ErrorAction Stop
            }
            catch {
                $reason = $_.Exception.Message
                Write-Warning "Failed to move '$($sourceFile.FullName)' to '$targetFile': $reason"
                $null = $notMoved.Add([pscustomobject]@{ Path = $sourceFile.FullName; Reason = $reason })
            }
        }

        $remainingFiles = @(Get-ChildItem -LiteralPath $sourceLocation -File -Recurse -Force -ErrorAction Stop)
        if ($remainingFiles.Count -eq 0) {
            Remove-Item -LiteralPath $sourceLocation -Force -ErrorAction Stop
            Write-Host "$sourceLocation Completed Moving to $targetFolder"
        }
        else {
            Write-Host "Leaving '$sourceLocation' because $($remainingFiles.Count) file(s) were not moved."
        }
    }
    catch {
        $reason = $_.Exception.Message
        Write-Warning "Failed to process '$sourceLocation': $reason"
        $null = $notMoved.Add([pscustomobject]@{ Path = $sourceLocation; Reason = $reason })
    }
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
