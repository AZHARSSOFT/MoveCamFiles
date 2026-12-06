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
        $destlocation = "E:\SriniC\Home-Cam\Tulip-B504\Y-"+$Year+"\"
        Write-Host $destlocation
        Write-Host $destMonth
        $newfolderName = $destlocation + $destMonth
        Write-Host $newfolderName
        if (Test-Path -Path $newfolderName) {         
            Write-Host "Folder $newfolderName already exists, moving to existing folder"
        }
        else {
            New-Item -Path $destlocation -Name $destMonth -ItemType "directory"
        }
        $destlocation = $destlocation + $destMonth + "\"
        $sourcelocation = $location + $folder.Name
        Write-Host "$sourcelocation Started Moving to $destlocation"
        Move-Item -Path $sourcelocation -Destination $destlocation
        Write-Host "$sourcelocation Completed Moving to $destlocation"
        Write-Host " "
    }
	
}

# Capture end time
$endTime = Get-Date
# Calculate elapsed time
$elapsed = $endTime - $startTime

Write-Host ("Move Started at " + $startTime.ToString("HH:mm:ss") +
            ", Completed at " + $endTime.ToString("HH:mm:ss") +
            ", Duration: " + $elapsed.ToString() +
            ", press any key to stop debugging")
Read-Host
