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

$requiredYearDestinations = @($foldersToMove | ForEach-Object { $_.YearDestination } | Sort-Object -Unique)
foreach ($yearDestination in $requiredYearDestinations) {
    if (-not (Test-Path -LiteralPath $yearDestination -PathType Container)) {
        Write-Error "Destination folder does not exist: $yearDestination"
        exit 1
    }
}

$failedFolders = @()
foreach ($move in $foldersToMove) {
    $folder = $move.Folder
    $yearDestination = $move.YearDestination
    $monthDestination = $move.MonthDestination
    $sourceLocation = Join-Path -Path $location -ChildPath $folder.Name
    $targetFolder = Join-Path -Path $monthDestination -ChildPath $folder.Name

    if (Test-Path -LiteralPath $targetFolder) {
        $reason = "Destination path already exists; skipped"
        Write-Warning "Skipping '$sourceLocation': '$targetFolder' already exists."
        $failedFolders += [pscustomobject]@{
            Folder      = $folder.Name
            Source      = $sourceLocation
            Destination = $targetFolder
            Reason      = $reason
        }
        continue
    }

    Write-Host "$sourceLocation Started Moving to $monthDestination"
    try {
        if (-not (Test-Path -LiteralPath $monthDestination -PathType Container)) {
            $monthName = Split-Path -Path $monthDestination -Leaf
            New-Item -Path $yearDestination -Name $monthName -ItemType "directory" -ErrorAction Stop | Out-Null
        }

        Move-Item -LiteralPath $sourceLocation -Destination $monthDestination -ErrorAction Stop
        Write-Host "$sourceLocation Completed Moving to $monthDestination"
    }
    catch {
        $reason = $_.Exception.Message
        Write-Warning "Failed to move '$sourceLocation' to '$monthDestination': $reason"
        $failedFolders += [pscustomobject]@{
            Folder      = $folder.Name
            Source      = $sourceLocation
            Destination = $targetFolder
            Reason      = $reason
        }
    }
    Write-Host " "
}

if ($foldersToMove.Count -eq 0) {
    Write-Host "No camera folders matching YYYYMMDDHH were found."
}
elseif ($failedFolders.Count -gt 0) {
    Write-Host "Folders not moved ($($failedFolders.Count)):"
    foreach ($failedFolder in $failedFolders) {
        Write-Host " - $($failedFolder.Folder): $($failedFolder.Reason)"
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
