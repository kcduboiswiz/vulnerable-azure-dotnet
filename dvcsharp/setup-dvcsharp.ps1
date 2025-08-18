# Requires -RunAsAdministrator
$ErrorActionPreference = "Stop"

$DOTNET_SDK_URL = "https://builds.dotnet.microsoft.com/dotnet/Sdk/3.1.426/dotnet-sdk-3.1.426-win-x64.exe"
$DOTNET_SDK_CHECKSUM = "0a9cc67349adaebb8b81754aae5d7c478a043e25661537d149c65b098c13446ec78626f23e7eab4c5a6539485888f4f0a200e539038bae0be9e45aaefc76c05b"
$DOTNET_BUNDLE_URL = "https://download.microsoft.com/download/3/a/3/3a3bda26-560d-4d8e-922e-6f6bc4553a84/DotNetCore.2.0.9-WindowsHosting.exe"
$DOTNET_BUNDLE_CHECKSUM = "bea34b32752c1a9ab589b43df68fbb90fc63c34564603619a4ac516d8732f37d4867f07602c4ce0c276ebe133a64bbcabe4586cb89459bb2b8929ef848e3b450"

$dotnetSdk = "C:\Program Files\dotnet\dotnet.exe"

$PROJECT_NAME = "dvapi"
$PROJECT_PORT = 5000
$PROJECT_PATH = "C:\dvcsharp-api"
$PROJECT_URL = "https://github.com/appsecco/dvcsharp-api/archive/refs/heads/master.zip"


function Get-Project {
    Write-Host "Starting DVCS# API setup..." -ForegroundColor Green

    # Create directory for the project if it doesn't exist
    if (-not (Test-Path $PROJECT_PATH)) {
        New-Item -ItemType Directory -Path $PROJECT_PATH -Force
    }
    Set-Location $PROJECT_PATH

    # Download and extract the repository
    Write-Host "Downloading DVCS# API..." -ForegroundColor Yellow
    $zipFile = "$env:TEMP\dvcsharp-api.zip"

    try {
        Invoke-WebRequest -Uri $PROJECT_URL -OutFile $zipFile
        
        Write-Host "Extracting files..." -ForegroundColor Yellow
        Expand-Archive -Path $zipFile -DestinationPath $env:TEMP -Force
        
        # Copy contents from the extracted folder to the project path
        Copy-Item -Path "$env:TEMP\dvcsharp-api-master\*" -Destination $PROJECT_PATH -Recurse -Force
        
        # Cleanup
        Remove-Item -Path $zipFile -Force
        Remove-Item -Path "$env:TEMP\dvcsharp-api-master" -Recurse -Force
        
        Write-Host "Download and extraction completed successfully." -ForegroundColor Green
    }
    catch {
        Write-Host "Error downloading or extracting the repository: $_" -ForegroundColor Red
        exit 1
    }
}
function Install-Component {
    param(
        [String] $Name,
        [String] $Url,
        [String] $Checksum
    )
    Write-Host "Install-Component: Installing $Name" -ForegroundColor Yellow

    $installFilePath = Join-Path -Path $env:TEMP -ChildPath "$Name.exe"

    Invoke-WebRequest -Uri $Url -OutFile $installFilePath
    Write-Host "Install-Component: Download completed for $Name" -ForegroundColor Yellow

    Write-Host "Verify the downloaded file checksum."

    $fileChecksum = Get-FileHash -Path $installFilePath -Algorithm SHA512

    if ($fileChecksum.Hash -ne $Checksum) {
        Write-Host "Install-Component: The file checksum did not match for $Name" -ForegroundColor Red
        return
    }

    Write-Host "Install-Component: Checkum valid" -ForegroundColor Yellow
    Write-Host "Install-Component: Start the component installation." -ForegroundColor Yellow
    $process = Start-Process -FilePath $installFilePath -ArgumentList '/install', '/quiet', '/norestart' -Wait -Passthru

    if ($process.ExitCode -eq 0) {
        Write-Error "An error occured during the .NET SDK installation."
        return
    }

    Write-Host "Install-Component: Component $Name installed successfully." -ForegroundColor Green
}

function Install-Prerequisite {
    # Install IIS if not already installed
    Write-Host "Installing IIS and required features..." -ForegroundColor Yellow
    $iisFeatures = @(
        "IIS-WebServerRole",
        "IIS-WebServer",
        "IIS-CommonHttpFeatures",
        "IIS-ManagementConsole",
        "IIS-HttpErrors",
        "IIS-HttpRedirect",
        "IIS-WindowsAuthentication",
        "IIS-StaticContent",
        "IIS-DefaultDocument",
        "IIS-HttpCompressionStatic",
        "IIS-DirectoryBrowsing",
        "IIS-WebSockets",
        "IIS-ApplicationInit",
        "IIS-ASPNET",
        "IIS-ASPNET45",
        "IIS-NetFxExtensibility45",
        "IIS-ISAPIExtensions",
        "IIS-ISAPIFilter",
        "IIS-HttpLogging"
    )

    foreach ($feature in $iisFeatures) {
        $featureState = Get-WindowsOptionalFeature -Online -FeatureName $feature
        if ($featureState.State -ne "Enabled") {
            Write-Host "Installing IIS feature: $feature" -ForegroundColor Yellow
            Enable-WindowsOptionalFeature -Online -FeatureName $feature -All -NoRestart
        }
    }

    # Download and install .NET SDK
    Write-Host "Install-Prerequisite: Installing .NET SDK" -ForegroundColor Blue
    Install-Component -Name "dotnet-sdk" -Url $DOTNET_SDK_URL -Checksum $DOTNET_SDK_CHECKSUM

    Write-Host "Install-Prerequisite: Install .NET hosting bundle" -ForegroundColor Blue
    Install-Component -Name "dotnet-hosting-bundle" -Url $DOTNET_BUNDLE_URL -Checksum $DOTNET_BUNDLE_CHECKSUM
}

function Build-Project {
    
    param(
        [String] $Name,
        [Int32] $Port = 5000
    )

    Write-Host "Build-Project: Restoring NuGet packages..." -ForegroundColor Yellow
    & $dotnetSdk restore
    & $dotnetSdk ef database update

    Write-Host "Build-Project: Building the project..." -ForegroundColor Yellow
    $ $dotnetSdk build --configuration Release

    Write-Host "Build-Project: Publishing the project..." -ForegroundColor Yellow
    $publishPath = "C:\inetpub\wwwroot\$Name"
    & $dotnetSdk publish -c Release -o $publishPath

    Write-Host "Build-Project: Configuring IIS..." -ForegroundColor Yellow
    Import-Module WebAdministration

    Write-Host "Build-Project: Create the application pool" -ForegroundColor Yellow
    if (-not (Test-Path "IIS:\AppPools\$Name")) {
        New-WebAppPool -Name $Name
        Set-ItemProperty "IIS:\AppPools\$Name" -Name "managedRuntimeVersion" -Value "v4.0"
        Set-ItemProperty "IIS:\AppPools\$Name" -Name "startMode" -Value "AlwaysRunning"
    }

    Write-Host "Build-Project: Create IIS Website $Name" -ForegroundColor Yellow
    if (-not (Get-Website -Name $Name)) {
        New-Website -Name $Name -PhysicalPath $publishPath -ApplicationPool $Name -Port $Port
        Start-Website -Name $Name
    }
}

# Main script instructions

Install-Prerequisite 
Get-Project
Build-Project -Name $PROJECT_NAME -Port $PROJECT_PORT

Write-Host "Setup completed successfully!" -ForegroundColor Green