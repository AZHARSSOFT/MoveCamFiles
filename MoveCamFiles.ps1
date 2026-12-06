# Capture start time
$startTime = Get-Date

$location = "G:\MIJIA_RECORD_VIDEO\"
$Year = "2026"
$destlocation = "E:\SriniC\Home-Cam\Tulip-B504\Y-"+$Year+"\"

if (-not (Test-Path -Path $location -PathType Container)) {
    Write-Error "Source folder does not exist: $location"
    exit 1
}

if (-not (Test-Path -Path $destlocation -PathType Container)) {
    Write-Error "Destination folder does not exist: $destlocation"
    exit 1
}

$cryptedFolders = Get-ChildItem -Path $location
$failedFolders = @()
foreach ($folder in $cryptedFolders) {
    if($folder.Name -like $Year+"*")
    {
        if($folder.Name -like $Year+"01*")
        {       
            $destMonth = "Jan-"+$Year 
        }       
        elseif($folder.Name -like $Year+"02*")
        {       
            $destMonth = "Feb-"+$Year 
        }   
        elseif($folder.Name -like $Year+"03*")
        {       
            $destMonth = "Mar-"+$Year 
        }  
        elseif($folder.Name -like $Year+"04*")
        {       
            $destMonth = "Apr-"+$Year 
        }  
        elseif($folder.Name -like $Year+"05*")
        {       
            $destMonth = "May-"+$Year 
        }  
        elseif($folder.Name -like $Year+"06*")
        {       
            $destMonth = "Jun-"+$Year 
        }  
        elseif($folder.Name -like $Year+"07*")
        {       
            $destMonth = "Jul-"+$Year 
        }  
        elseif($folder.Name -like $Year+"08*")
        {       
            $destMonth = "Aug-"+$Year 
        }  
        elseif($folder.Name -like $Year+"09*")
        {       
            $destMonth = "Sep-"+$Year 
        }  
        elseif($folder.Name -like $Year+"10*")
        {       
            $destMonth = "Oct-"+$Year 
        }  
        elseif($folder.Name -like $Year+"11*")
        {       
            $destMonth = "Nov-"+$Year 
        }  
        elseif($folder.Name -like $Year+"12*")
        {       
            $destMonth = "Dec-"+$Year 
        }  
        $monthDestination = Join-Path -Path $destlocation -ChildPath $destMonth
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
                New-Item -Path $destlocation -Name $destMonth -ItemType "directory" -ErrorAction Stop | Out-Null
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
	
}

if ($failedFolders.Count -gt 0) {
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
