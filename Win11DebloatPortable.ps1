#Requires -Version 5.1
<#
.SYNOPSIS
    Win11DebloatMinimal - Dayline Utility (Portable Windows 11 Debloater & Optimizer)
.DESCRIPTION
    Single-file WPF/XAML GUI utility inspired by Sophia Script & Chris Titus WinUtil.
    Includes async AppX removal, registry tweaks, Winget installs, Winget app update checks,
    and GitHub push detection for https://github.com/mydayline/Windows-Debloater.
#>

# --- Auto-Elevate to Administrator ---
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Start-Process -FilePath "powershell.exe" -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`"" -Verb RunAs
    exit
}

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms

# --- Paths & Environment ---
$ScriptDir     = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent ([System.Diagnostics.Process]::GetCurrentProcess().MainModule.FileName) }
$BackupDir     = Join-Path $ScriptDir "Backups"
$IconPath      = Join-Path $ScriptDir "dayline.ico"
$RepoStateFile = Join-Path $BackupDir "repo_state.json"
$RepoOwner     = "mydayline"
$RepoName      = "Windows-Debloater"
if (-not (Test-Path $BackupDir)) { New-Item -ItemType Directory -Path $BackupDir -Force | Out-Null }

# --- System Metadata ---
$osReg    = Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion"
$buildNum = $osReg.CurrentBuildNumber
$dispVer  = if ($osReg.DisplayVersion) { $osReg.DisplayVersion } else { "Unknown" }
$ramGB    = [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB, 1)
$diskFree = [math]::Round((Get-PSDrive C).Free / 1GB, 1)
$pcName   = $env:COMPUTERNAME

# --- AppX Debloat Definitions (Safe Defaults) ---
$AppxCatalog = @(
    @{ Id="BingNews";        Name="Microsoft News";       Category="Media";   Package="Microsoft.BingNews";                   Default=$true  }
    @{ Id="BingWeather";     Name="MSN Weather";          Category="Media";   Package="Microsoft.BingWeather";                Default=$true  }
    @{ Id="Clipchamp";       Name="Clipchamp Video";      Category="Media";   Package="Clipchamp.Clipchamp";                  Default=$true  }
    @{ Id="Copilot";         Name="Windows Copilot";      Category="AI";      Package="Microsoft.Copilot";                    Default=$true  }
    @{ Id="Cortana";         Name="Cortana";              Category="AI";      Package="Microsoft.549981C3F5F10";              Default=$true  }
    @{ Id="FeedbackHub";     Name="Feedback Hub";         Category="System";  Package="Microsoft.WindowsFeedbackHub";         Default=$true  }
    @{ Id="GetHelp";         Name="Get Help";             Category="System";  Package="Microsoft.GetHelp";                    Default=$true  }
    @{ Id="GetStarted";      Name="Tips / Get Started";   Category="System";  Package="Microsoft.Getstarted";                 Default=$true  }
    @{ Id="Solitaire";       Name="Solitaire Collection"; Category="Games";   Package="Microsoft.MicrosoftSolitaireCollection"; Default=$true }
    @{ Id="StickyNotes";     Name="Sticky Notes";         Category="System";  Package="Microsoft.MicrosoftStickyNotes";       Default=$false }
    @{ Id="Teams";           Name="Teams (Personal)";     Category="Social";  Package="MicrosoftTeams";                       Default=$true  }
    @{ Id="Todo";            Name="Microsoft To Do";      Category="System";  Package="Microsoft.Todos";                      Default=$false }
    @{ Id="XboxApp";         Name="Xbox App";             Category="Games";   Package="Microsoft.GamingApp";                  Default=$false }
    @{ Id="XboxOverlay";     Name="Xbox Game Bar Overlay";Category="Games";   Package="Microsoft.XboxGamingOverlay";          Default=$false }
    @{ Id="YourPhone";       Name="Phone Link";           Category="Social";  Package="Microsoft.YourPhone";                  Default=$false }
    @{ Id="ZuneMusic";       Name="Media Player (Legacy)";Category="Media";   Package="Microsoft.ZuneMusic";                  Default=$false }
    @{ Id="ZuneVideo";       Name="Movies & TV";          Category="Media";   Package="Microsoft.ZuneVideo";                  Default=$true  }
)

# --- Winget Essential Apps ---
$WingetCatalog = @(
    @{ Id="7zip";       Name="7-Zip";              Desc="Fast file archiver";         Pkg="7zip.7zip" }
    @{ Id="PowerToys";  Name="Microsoft PowerToys";Desc="Windows power-user suite";   Pkg="Microsoft.PowerToys" }
    @{ Id="Brave";      Name="Brave Browser";      Desc="Privacy-focused Chromium";   Pkg="Brave.Brave" }
    @{ Id="NotepadPP";  Name="Notepad++";          Desc="Lightweight code editor";    Pkg="Notepad++.Notepad++" }
    @{ Id="VLC";        Name="VLC Media Player";   Desc="Universal media player";     Pkg="VideoLAN.VLC" }
    @{ Id="Git";        Name="Git for Windows";    Desc="Version control CLI";        Pkg="Git.Git" }
    @{ Id="Terminal";   Name="Windows Terminal";   Desc="Modern tabbed terminal";     Pkg="Microsoft.WindowsTerminal" }
    @{ Id="Everything"; Name="Voidtools Everything";Desc="Instant NTFS file search";  Pkg="voidtools.Everything" }
)

# --- XAML UI (Dayline Compact Dark Mode) ---
[xml]$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Win11DebloatMinimal - Dayline Utility" Height="700" Width="1040"
        WindowStartupLocation="CenterScreen" Background="#0F1117"
        Foreground="#E5E7EB" FontFamily="Segoe UI" ResizeMode="CanMinimize">
    <Window.Resources>
        <Style TargetType="Button" x:Key="NavBtn">
            <Setter Property="Background" Value="Transparent"/>
            <Setter Property="Foreground" Value="#9CA3AF"/>
            <Setter Property="BorderThickness" Value="0"/>
            <Setter Property="Padding" Value="14,10"/>
            <Setter Property="HorizontalContentAlignment" Value="Left"/>
            <Setter Property="FontSize" Value="13"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="border" Background="{TemplateBinding Background}" CornerRadius="8" Margin="6,2">
                            <ContentPresenter Margin="{TemplateBinding Padding}" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="border" Property="Background" Value="#1E2433"/>
                                <Setter Property="Foreground" Value="#FFFFFF"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style TargetType="Button" x:Key="ActionBtn">
            <Setter Property="Background" Value="#3B82F6"/>
            <Setter Property="Foreground" Value="White"/>
            <Setter Property="BorderThickness" Value="0"/>
            <Setter Property="Padding" Value="14,8"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="FontSize" Value="12.5"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="border" Background="{TemplateBinding Background}" CornerRadius="6">
                            <ContentPresenter Margin="{TemplateBinding Padding}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="border" Property="Opacity" Value="0.88"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="border" Property="Opacity" Value="0.45"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style TargetType="CheckBox">
            <Setter Property="Foreground" Value="#E5E7EB"/>
            <Setter Property="FontSize" Value="12.5"/>
            <Setter Property="VerticalContentAlignment" Value="Center"/>
            <Setter Property="Cursor" Value="Hand"/>
        </Style>
    </Window.Resources>

    <Grid>
        <Grid.ColumnDefinitions>
            <ColumnDefinition Width="215"/>
            <ColumnDefinition Width="*"/>
        </Grid.ColumnDefinitions>

        <!-- Sidebar -->
        <Border Grid.Column="0" Background="#141821" BorderBrush="#232936" BorderThickness="0,0,1,0">
            <DockPanel LastChildFill="True">
                <StackPanel DockPanel.Dock="Top" Margin="14,18,14,14">
                    <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                        <Border x:Name="SidebarIconWrap" Width="32" Height="32" CornerRadius="8" Background="#1B2233" Margin="0,0,10,0" ClipToBounds="True">
                            <Grid>
                                <TextBlock x:Name="SidebarIconFallback" Text="D" Foreground="White" FontWeight="Bold" FontSize="15" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                <Image x:Name="SidebarLogo" Width="32" Height="32" Stretch="UniformToFill" RenderOptions.BitmapScalingMode="HighQuality"/>
                            </Grid>
                        </Border>
                        <StackPanel VerticalAlignment="Center">
                            <TextBlock Text="Win11Debloat" FontWeight="Bold" FontSize="14" Foreground="White"/>
                            <TextBlock Text="Dayline Utility" FontSize="10.5" Foreground="#6B7280"/>
                        </StackPanel>
                    </StackPanel>
                </StackPanel>

                <StackPanel DockPanel.Dock="Bottom" Margin="14,10,14,14">
                    <Border Background="#1B202C" CornerRadius="8" Padding="10">
                        <StackPanel>
                            <TextBlock Text="ADMIN ELEVATED" FontSize="9.5" FontWeight="Bold" Foreground="#10B981"/>
                            <TextBlock x:Name="SidebarBuildTxt" Text="Win11" FontSize="11" Foreground="#9CA3AF" Margin="0,2,0,0"/>
                            <TextBlock x:Name="SidebarRepoStatus" Text="Repo: Checking..." FontSize="10" Foreground="#6B7280" Margin="0,4,0,0" TextWrapping="Wrap"/>
                        </StackPanel>
                    </Border>
                </StackPanel>

                <StackPanel Margin="0,6,0,0">
                    <Button x:Name="BtnNavOverview" Content="Overview &amp; Presets" Style="{StaticResource NavBtn}" Background="#1E2433" Foreground="White"/>
                    <Button x:Name="BtnNavApps"     Content="App Debloat"            Style="{StaticResource NavBtn}"/>
                    <Button x:Name="BtnNavTweaks"   Content="System Tweaks"          Style="{StaticResource NavBtn}"/>
                    <Button x:Name="BtnNavWinget"   Content="Quick Install &amp; Updates" Style="{StaticResource NavBtn}"/>
                    <Button x:Name="BtnNavLogs"     Content="Live Log &amp; Undo"    Style="{StaticResource NavBtn}"/>
                </StackPanel>
            </DockPanel>
        </Border>

        <!-- Main Workspace -->
        <Grid Grid.Column="1" Margin="20,16,20,16">
            <Grid.RowDefinitions>
                <RowDefinition Height="Auto"/>
                <RowDefinition Height="*"/>
                <RowDefinition Height="Auto"/>
            </Grid.RowDefinitions>

            <!-- Top Header -->
            <DockPanel Grid.Row="0" Margin="0,0,0,14">
                <StackPanel>
                    <TextBlock x:Name="PageTitle" Text="Overview &amp; Presets" FontSize="20" FontWeight="Bold" Foreground="White"/>
                    <TextBlock x:Name="PageSubtitle" Text="Detect system status, check GitHub pushes, or apply a 1-click profile." FontSize="12" Foreground="#9CA3AF" Margin="0,2,0,0"/>
                </StackPanel>
                <StackPanel Orientation="Horizontal" DockPanel.Dock="Right" VerticalAlignment="Center">
                    <Button x:Name="BtnCheckRepo" Content="Check Repo Push" Background="#1F2937" Style="{StaticResource ActionBtn}" Margin="0,0,10,0"/>
                    <CheckBox x:Name="ChkRestorePoint" Content="Auto Restore Point" IsChecked="True" VerticalAlignment="Center" Foreground="#10B981"/>
                </StackPanel>
            </DockPanel>

            <!-- Tab Views -->
            <Grid Grid.Row="1">
                <!-- 1. Overview -->
                <StackPanel x:Name="ViewOverview" Visibility="Visible">
                    <UniformGrid Columns="3" Margin="0,0,0,14">
                        <Border Background="#181C26" CornerRadius="10" Padding="14" Margin="0,0,8,0" BorderBrush="#232936" BorderThickness="1">
                            <StackPanel>
                                <TextBlock Text="WINDOWS BUILD" FontSize="10" FontWeight="Bold" Foreground="#6B7280"/>
                                <TextBlock x:Name="CardBuild" Text="-" FontSize="18" FontWeight="Bold" Foreground="White" Margin="0,4,0,0"/>
                                <TextBlock x:Name="CardPC" Text="-" FontSize="11" Foreground="#9CA3AF" Margin="0,2,0,0"/>
                            </StackPanel>
                        </Border>
                        <Border Background="#181C26" CornerRadius="10" Padding="14" Margin="4,0,4,0" BorderBrush="#232936" BorderThickness="1">
                            <StackPanel>
                                <TextBlock Text="SYSTEM MEMORY" FontSize="10" FontWeight="Bold" Foreground="#6B7280"/>
                                <TextBlock x:Name="CardRam" Text="-" FontSize="18" FontWeight="Bold" Foreground="White" Margin="0,4,0,0"/>
                                <TextBlock Text="Total Physical RAM" FontSize="11" Foreground="#9CA3AF" Margin="0,2,0,0"/>
                            </StackPanel>
                        </Border>
                        <Border Background="#181C26" CornerRadius="10" Padding="14" Margin="8,0,0,0" BorderBrush="#232936" BorderThickness="1">
                            <StackPanel>
                                <TextBlock Text="GITHUB REPO PUSH" FontSize="10" FontWeight="Bold" Foreground="#6B7280"/>
                                <TextBlock x:Name="CardRepoSha" Text="Checking..." FontSize="16" FontWeight="Bold" Foreground="White" Margin="0,4,0,0"/>
                                <TextBlock x:Name="CardRepoMeta" Text="mydayline/Windows-Debloater" FontSize="11" Foreground="#9CA3AF" Margin="0,2,0,0"/>
                            </StackPanel>
                        </Border>
                    </UniformGrid>

                    <TextBlock Text="1-CLICK PROFILES" FontSize="11" FontWeight="Bold" Foreground="#6B7280" Margin="0,4,0,8"/>
                    <UniformGrid Columns="3" Margin="0,0,0,10">
                        <Border Background="#181C26" CornerRadius="10" Padding="14" Margin="0,0,6,0" BorderBrush="#232936" BorderThickness="1">
                            <StackPanel>
                                <TextBlock Text="Minimal (Safe)" FontSize="14" FontWeight="Bold" Foreground="White"/>
                                <TextBlock Text="Privacy only: telemetry, Bing Search, Copilot/Recall policy and Start suggestions off." TextWrapping="Wrap" FontSize="11.5" Foreground="#9CA3AF" Margin="0,4,0,10"/>
                                <Button x:Name="BtnPresetMinimal" Content="Apply Minimal" Style="{StaticResource ActionBtn}" HorizontalAlignment="Left"/>
                            </StackPanel>
                        </Border>
                        <Border Background="#181C26" CornerRadius="10" Padding="14" Margin="3,0,3,0" BorderBrush="#232936" BorderThickness="1">
                            <StackPanel>
                                <TextBlock Text="Balanced / Dev" FontSize="14" FontWeight="Bold" Foreground="White"/>
                                <TextBlock Text="Minimal + classic context menu, file extensions, hidden files, End Task on taskbar." TextWrapping="Wrap" FontSize="11.5" Foreground="#9CA3AF" Margin="0,4,0,10"/>
                                <Button x:Name="BtnPresetBalanced" Content="Apply Balanced" Background="#10B981" Style="{StaticResource ActionBtn}" HorizontalAlignment="Left"/>
                            </StackPanel>
                        </Border>
                        <Border Background="#181C26" CornerRadius="10" Padding="14" Margin="6,0,0,0" BorderBrush="#232936" BorderThickness="1">
                            <StackPanel>
                                <TextBlock Text="Gaming Mode" FontSize="14" FontWeight="Bold" Foreground="White"/>
                                <TextBlock Text="Minimal privacy set + GameDVR background capture off + End Task." TextWrapping="Wrap" FontSize="11.5" Foreground="#9CA3AF" Margin="0,4,0,10"/>
                                <Button x:Name="BtnPresetGaming" Content="Apply Gaming" Background="#8B5CF6" Style="{StaticResource ActionBtn}" HorizontalAlignment="Left"/>
                            </StackPanel>
                        </Border>
                    </UniformGrid>
                    <UniformGrid Columns="2">
                        <Border Background="#181C26" CornerRadius="10" Padding="14" Margin="0,0,6,0" BorderBrush="#232936" BorderThickness="1">
                            <StackPanel>
                                <TextBlock Text="Revert All" FontSize="14" FontWeight="Bold" Foreground="White"/>
                                <TextBlock Text="Restores every registry value and service changed by this tool, using the undo journals in Backups. App removals are not reversible." TextWrapping="Wrap" FontSize="11.5" Foreground="#9CA3AF" Margin="0,4,0,10"/>
                                <Button x:Name="BtnPresetRevertAll" Content="Revert All Tweaks" Background="#EF4444" Style="{StaticResource ActionBtn}" HorizontalAlignment="Left"/>
                            </StackPanel>
                        </Border>
                        <Border Background="#181C26" CornerRadius="10" Padding="14" Margin="6,0,0,0" BorderBrush="#232936" BorderThickness="1">
                            <StackPanel>
                                <TextBlock Text="Safety &amp; Updates" FontSize="14" FontWeight="Bold" Foreground="White"/>
                                <TextBlock Text="Create a restore point, undo the last change set, or check app updates." TextWrapping="Wrap" FontSize="11.5" Foreground="#9CA3AF" Margin="0,4,0,10"/>
                                <StackPanel Orientation="Horizontal">
                                    <Button x:Name="BtnCreateRestore" Content="Restore Point" Background="#374151" Style="{StaticResource ActionBtn}" Margin="0,0,6,0"/>
                                    <Button x:Name="BtnRevertBackup" Content="Undo Last" Background="#B45309" Style="{StaticResource ActionBtn}" Margin="0,0,6,0"/>
                                    <Button x:Name="BtnQuickCheckUpdates" Content="Check Updates" Background="#0EA5E9" Style="{StaticResource ActionBtn}"/>
                                </StackPanel>
                            </StackPanel>
                        </Border>
                    </UniformGrid>
                </StackPanel>

                <!-- 2. App Debloat -->
                <Grid x:Name="ViewApps" Visibility="Collapsed">
                    <Grid.RowDefinitions>
                        <RowDefinition Height="Auto"/>
                        <RowDefinition Height="*"/>
                        <RowDefinition Height="Auto"/>
                    </Grid.RowDefinitions>
                    <DockPanel Grid.Row="0" Margin="0,0,0,10">
                        <TextBox x:Name="TxtAppSearch" Width="260" Padding="8,6" Background="#181C26" Foreground="White" BorderBrush="#2D3548" BorderThickness="1" Text="" ToolTip="Filter apps by name or category"/>
                        <StackPanel Orientation="Horizontal" DockPanel.Dock="Right" HorizontalAlignment="Right">
                            <Button x:Name="BtnAppsSelectDefault" Content="Select Safe" Background="#374151" Style="{StaticResource ActionBtn}" Margin="0,0,6,0"/>
                            <Button x:Name="BtnAppsClear" Content="Clear All" Background="#374151" Style="{StaticResource ActionBtn}"/>
                        </StackPanel>
                    </DockPanel>
                    <Border Grid.Row="1" Background="#181C26" CornerRadius="10" BorderBrush="#232936" BorderThickness="1" Padding="10">
                        <ScrollViewer VerticalScrollBarVisibility="Auto">
                            <WrapPanel x:Name="AppsPanel" Orientation="Horizontal"/>
                        </ScrollViewer>
                    </Border>
                    <DockPanel Grid.Row="2" Margin="0,10,0,0">
                        <TextBlock Text="Store &amp; Winget dependencies are protected automatically." FontSize="11" Foreground="#6B7280" VerticalAlignment="Center"/>
                        <Button x:Name="BtnRemoveApps" DockPanel.Dock="Right" Content="Remove Selected Apps" Background="#EF4444" Style="{StaticResource ActionBtn}"/>
                    </DockPanel>
                </Grid>

                <!-- 3. System Tweaks -->
                <Grid x:Name="ViewTweaks" Visibility="Collapsed">
                    <Grid.RowDefinitions>
                        <RowDefinition Height="*"/>
                        <RowDefinition Height="Auto"/>
                    </Grid.RowDefinitions>
                    <ScrollViewer Grid.Row="0" VerticalScrollBarVisibility="Auto">
                        <StackPanel>
                            <Border Background="#181C26" CornerRadius="10" Padding="14" Margin="0,0,0,10" BorderBrush="#232936" BorderThickness="1">
                                <StackPanel>
                                    <TextBlock Text="PRIVACY &amp; TELEMETRY" FontSize="11" FontWeight="Bold" Foreground="#3B82F6" Margin="0,0,0,8"/>
                                    <CheckBox x:Name="TwkTelemetry" Content="Disable Windows Telemetry (AllowTelemetry = 0, DiagTrack off)" IsChecked="True" Margin="0,0,0,6"/>
                                    <CheckBox x:Name="TwkBingSearch" Content="Disable Bing Web Search in Start Menu" IsChecked="True" Margin="0,0,0,6"/>
                                    <CheckBox x:Name="TwkCopilot" Content="Disable Windows Copilot &amp; Recall AI Policies" IsChecked="True" Margin="0,0,0,6"/>
                                    <CheckBox x:Name="TwkTips" Content="Disable Start Menu Suggestions &amp; Consumer Content" IsChecked="True"/>
                                </StackPanel>
                            </Border>

                            <Border Background="#181C26" CornerRadius="10" Padding="14" Margin="0,0,0,10" BorderBrush="#232936" BorderThickness="1">
                                <StackPanel>
                                    <TextBlock Text="TASKBAR &amp; EXPLORER UI" FontSize="11" FontWeight="Bold" Foreground="#10B981" Margin="0,0,0,8"/>
                                    <CheckBox x:Name="TwkClassicMenu" Content="Restore Classic Windows 10 Right-Click Context Menu" IsChecked="True" Margin="0,0,0,6"/>
                                    <CheckBox x:Name="TwkFileExt" Content="Always Show File Extensions in Explorer" IsChecked="True" Margin="0,0,0,6"/>
                                    <CheckBox x:Name="TwkHiddenFiles" Content="Show Hidden Files &amp; Folders" IsChecked="False" Margin="0,0,0,6"/>
                                    <CheckBox x:Name="TwkTaskbarLeft" Content="Align Taskbar Icons to the Left" IsChecked="False" Margin="0,0,0,6"/>
                                    <CheckBox x:Name="TwkEndTask" Content="Enable 'End Task' on Taskbar Right-Click" IsChecked="True"/>
                                </StackPanel>
                            </Border>

                            <Border Background="#181C26" CornerRadius="10" Padding="14" BorderBrush="#232936" BorderThickness="1">
                                <StackPanel>
                                    <TextBlock Text="PERFORMANCE &amp; GAMING" FontSize="11" FontWeight="Bold" Foreground="#8B5CF6" Margin="0,0,0,8"/>
                                    <CheckBox x:Name="TwkGameDVR" Content="Disable Xbox GameDVR Background Recording" IsChecked="True" Margin="0,0,0,6"/>
                                    <CheckBox x:Name="TwkRestartExplorer" Content="Restart Windows Explorer Automatically After Tweaks" IsChecked="True"/>
                                </StackPanel>
                            </Border>
                        </StackPanel>
                    </ScrollViewer>
                    <Button x:Name="BtnApplyTweaks" Grid.Row="1" Content="Apply Selected Tweaks" Style="{StaticResource ActionBtn}" HorizontalAlignment="Right" Margin="0,10,0,0"/>
                </Grid>

                <!-- 4. Winget Install & Auto-Updates -->
                <Grid x:Name="ViewWinget" Visibility="Collapsed">
                    <Grid.RowDefinitions>
                        <RowDefinition Height="*"/>
                        <RowDefinition Height="Auto"/>
                    </Grid.RowDefinitions>
                    <Border Grid.Row="0" Background="#181C26" CornerRadius="10" BorderBrush="#232936" BorderThickness="1" Padding="12">
                        <ScrollViewer VerticalScrollBarVisibility="Auto">
                            <WrapPanel x:Name="WingetPanel" Orientation="Horizontal"/>
                        </ScrollViewer>
                    </Border>
                    <DockPanel Grid.Row="1" Margin="0,10,0,0">
                        <CheckBox x:Name="ChkAutoCheckUpdates" Content="Check updates on launch" IsChecked="True" VerticalAlignment="Center" Foreground="#9CA3AF"/>
                        <StackPanel Orientation="Horizontal" DockPanel.Dock="Right">
                            <Button x:Name="BtnCheckUpdates" Content="Check App Updates" Background="#0EA5E9" Style="{StaticResource ActionBtn}" Margin="0,0,6,0"/>
                            <Button x:Name="BtnUpdateAllWinget" Content="Update All Apps" Background="#8B5CF6" Style="{StaticResource ActionBtn}" Margin="0,0,6,0"/>
                            <Button x:Name="BtnInstallWinget" Content="Install Selected" Background="#10B981" Style="{StaticResource ActionBtn}"/>
                        </StackPanel>
                    </DockPanel>
                </Grid>

                <!-- 5. Live Log & Undo -->
                <Grid x:Name="ViewLogs" Visibility="Collapsed">
                    <Grid.RowDefinitions>
                        <RowDefinition Height="*"/>
                        <RowDefinition Height="Auto"/>
                    </Grid.RowDefinitions>
                    <Border Grid.Row="0" Background="#0A0C10" CornerRadius="10" BorderBrush="#232936" BorderThickness="1" Padding="10">
                        <TextBox x:Name="TxtLog" Background="Transparent" Foreground="#D1D5DB" BorderThickness="0"
                                 IsReadOnly="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto"
                                 FontFamily="Consolas" FontSize="11.5"/>
                    </Border>
                    <DockPanel Grid.Row="1" Margin="0,10,0,0">
                        <TextBlock x:Name="TxtBackupPath" Text="Backups saved to: .\Backups\" FontSize="11" Foreground="#6B7280" VerticalAlignment="Center"/>
                        <StackPanel Orientation="Horizontal" DockPanel.Dock="Right">
                            <Button x:Name="BtnOpenBackups" Content="Open Backups Folder" Background="#374151" Style="{StaticResource ActionBtn}" Margin="0,0,6,0"/>
                            <Button x:Name="BtnClearLog" Content="Clear Log" Background="#374151" Style="{StaticResource ActionBtn}"/>
                        </StackPanel>
                    </DockPanel>
                </Grid>
            </Grid>

            <!-- Footer Status Bar -->
            <Border Grid.Row="2" Background="#141821" CornerRadius="6" Padding="10,6" Margin="0,12,0,0" BorderBrush="#232936" BorderThickness="1">
                <DockPanel>
                    <TextBlock x:Name="StatusText" Text="Ready." FontSize="11.5" Foreground="#9CA3AF" VerticalAlignment="Center"/>
                    <ProgressBar x:Name="StatusProgress" DockPanel.Dock="Right" Width="150" Height="8" IsIndeterminate="False" Visibility="Collapsed" VerticalAlignment="Center"/>
                </DockPanel>
            </Border>
        </Grid>
    </Grid>
</Window>
"@

# --- Load Window & Named Controls ---
$reader = New-Object System.Xml.XmlNodeReader $xaml
$window = [Windows.Markup.XamlReader]::Load($reader)

$controls = @{}
$xaml.SelectNodes("//*[@*[local-name()='Name']]") | ForEach-Object {
    $name = $_.Attributes["x:Name"].Value
    if ($name) { $controls[$name] = $window.FindName($name) }
}

# --- Apply Dayline Window, Taskbar & Sidebar Icon ---
if (Test-Path $IconPath) {
    try {
        $bmp = New-Object System.Windows.Media.Imaging.BitmapImage
        $bmp.BeginInit()
        $bmp.UriSource = [Uri]::new($IconPath)
        $bmp.CacheOption = [System.Windows.Media.BitmapCacheOption]::OnLoad
        $bmp.EndInit()
        $window.Icon = $bmp
        $controls.SidebarLogo.Source = $bmp
        $controls.SidebarIconFallback.Visibility = "Collapsed"
    } catch { }
}

# --- Populate System Info ---
$controls.CardBuild.Text       = "Win11 $dispVer"
$controls.CardPC.Text          = "Build $buildNum | $pcName"
$controls.CardRam.Text         = "$ramGB GB"
$controls.SidebarBuildTxt.Text = "Build $buildNum ($dispVer)"
$controls.TxtBackupPath.Text   = "Backups: $BackupDir"

# --- Populate Dynamic Checkboxes ---
$AppCheckboxes = @()
$AppBorders = @{}
foreach ($app in $AppxCatalog) {
    $border = New-Object Windows.Controls.Border
    $border.Width = 230; $border.Margin = "4"; $border.Padding = "10,8"
    $border.CornerRadius = "6"; $border.Background = "#11151E"
    $border.BorderBrush = "#232936"; $border.BorderThickness = "1"
    $cb = New-Object Windows.Controls.CheckBox
    $cb.Content = "$($app.Name)  [$($app.Category)]"
    $cb.IsChecked = $app.Default
    $cb.Tag = $app
    $border.Child = $cb
    $AppCheckboxes += $cb
    $AppBorders[$app.Id] = $border
    $controls.AppsPanel.Children.Add($border) | Out-Null
}
function Filter-AppList([string]$filter = "") {
    foreach ($cb in $AppCheckboxes) {
        $a = $cb.Tag
        $show = (-not $filter) -or ($a.Name -like "*$filter*") -or ($a.Category -like "*$filter*")
        $AppBorders[$a.Id].Visibility = if ($show) { "Visible" } else { "Collapsed" }
    }
}

$WingetCheckboxes = @()
foreach ($w in $WingetCatalog) {
    $border = New-Object Windows.Controls.Border
    $border.Width = 350
    $border.Margin = "4"
    $border.Padding = "12,10"
    $border.CornerRadius = "6"
    $border.Background = "#11151E"
    $border.BorderBrush = "#232936"
    $border.BorderThickness = "1"

    $sp = New-Object Windows.Controls.StackPanel
    $cb = New-Object Windows.Controls.CheckBox
    $cb.Content = $w.Name
    $cb.FontWeight = "SemiBold"
    $cb.Tag = $w
    $desc = New-Object Windows.Controls.TextBlock
    $desc.Text = "$($w.Desc)  |  $($w.Pkg)"
    $desc.FontSize = "11"
    $desc.Foreground = "#6B7280"
    $desc.Margin = "22,2,0,0"

    $sp.Children.Add($cb) | Out-Null
    $sp.Children.Add($desc) | Out-Null
    $border.Child = $sp
    $WingetCheckboxes += $cb
    $controls.WingetPanel.Children.Add($border) | Out-Null
}

# --- Logging & Navigation ---
function Write-Log([string]$Level, [string]$Message) {
    $ts = Get-Date -Format "HH:mm:ss"
    $line = "[$ts] [$Level] $Message`r`n"
    $window.Dispatcher.Invoke([action]{
        $controls.TxtLog.AppendText($line)
        $controls.TxtLog.ScrollToEnd()
        $controls.StatusText.Text = $Message
    })
}

$views = @{
    Overview = @{ Panel=$controls.ViewOverview; Btn=$controls.BtnNavOverview; Title="Overview & Presets"; Sub="Detect system status, check GitHub pushes, or apply a 1-click profile." }
    Apps     = @{ Panel=$controls.ViewApps;     Btn=$controls.BtnNavApps;     Title="App Debloat"; Sub="Remove preinstalled UWP bloatware safely. Core Store & Winget packages stay protected." }
    Tweaks   = @{ Panel=$controls.ViewTweaks;   Btn=$controls.BtnNavTweaks;   Title="System Tweaks"; Sub="Sophia-inspired registry & policy toggles with automatic backup." }
    Winget   = @{ Panel=$controls.ViewWinget;   Btn=$controls.BtnNavWinget;   Title="Quick Install & Updates"; Sub="Install essential apps or check/upgrade all installed Winget packages." }
    Logs     = @{ Panel=$controls.ViewLogs;     Btn=$controls.BtnNavLogs;     Title="Live Log & Undo"; Sub="Real-time command output, update checks, and registry backup management." }
}

function Show-Tab([string]$key) {
    foreach ($k in $views.Keys) {
        $views[$k].Panel.Visibility = if ($k -eq $key) { "Visible" } else { "Collapsed" }
        $views[$k].Btn.Background   = if ($k -eq $key) { "#1E2433" } else { "Transparent" }
        $views[$k].Btn.Foreground   = if ($k -eq $key) { "#FFFFFF" } else { "#9CA3AF" }
    }
    $controls.PageTitle.Text    = $views[$key].Title
    $controls.PageSubtitle.Text = $views[$key].Sub
}

$controls.BtnNavOverview.Add_Click({ Show-Tab "Overview" })
$controls.BtnNavApps.Add_Click({ Show-Tab "Apps" })
$controls.BtnNavTweaks.Add_Click({ Show-Tab "Tweaks" })
$controls.BtnNavWinget.Add_Click({ Show-Tab "Winget" })
$controls.BtnNavLogs.Add_Click({ Show-Tab "Logs" })

# --- Async Worker Helper (Runspaces keep GUI responsive) ---
$AsyncPrelude = @'
function LogA($lvl, $msg) {
    $ts = Get-Date -Format "HH:mm:ss"
    $window.Dispatcher.Invoke([action]{ $controls.TxtLog.AppendText("[$ts] [$lvl] $msg`r`n"); $controls.TxtLog.ScrollToEnd(); $controls.StatusText.Text = $msg })
}
function Busy([bool]$on, [string]$done = "") {
    $window.Dispatcher.Invoke([action]{
        if ($on) { $controls.StatusProgress.Visibility = "Visible"; $controls.StatusProgress.IsIndeterminate = $true }
        else     { $controls.StatusProgress.Visibility = "Collapsed"; if ($done) { $controls.StatusText.Text = $done } }
    })
}
# Undo journal: records the previous state of every value/service BEFORE it is changed.
$global:Journal = @()
function Set-RegJ([string]$Path, [string]$Name, $Value, [string]$Type = "DWord", [string]$UndoRoot = "") {
    $keyExisted = Test-Path $Path
    $rootExisted = if ($UndoRoot) { Test-Path $UndoRoot } else { $true }
    $existed = $false; $old = $null; $oldType = $null
    if ($keyExisted) {
        $item = Get-Item $Path
        if ($item.GetValueNames() -contains $Name) {
            $existed = $true
            $old = $item.GetValue($Name, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
            $oldType = $item.GetValueKind($Name).ToString()
        }
    } else { New-Item -Path $Path -Force | Out-Null }
    Set-ItemProperty -Path $Path -Name $Name -Value $Value -Type $Type -ErrorAction Stop
    $global:Journal += [pscustomobject]@{
        Kind="Reg"; Path=$Path; Name=$Name; KeyExisted=$keyExisted; Existed=$existed; Old=$old; OldType=$oldType
        RemoveKey = $(if (-not $rootExisted) { $UndoRoot } else { $null })
    }
}
function Set-ServiceJ([string]$Svc) {
    $s = Get-Service -Name $Svc -ErrorAction SilentlyContinue
    if (-not $s) { return }
    $global:Journal += [pscustomobject]@{ Kind="Svc"; Name=$Svc; StartType=$s.StartType.ToString(); Running=($s.Status -eq "Running") }
    Stop-Service $Svc -Force -ErrorAction SilentlyContinue
    Set-Service $Svc -StartupType Disabled -ErrorAction Stop
}
function Save-Journal {
    if ($global:Journal.Count -gt 0) {
        $f = Join-Path $BackupDir ("undo_{0}.json" -f (Get-Date -Format "yyyyMMdd_HHmmss_fff"))
        ConvertTo-Json -InputObject @($global:Journal) -Depth 4 | Set-Content -Path $f -Encoding UTF8
        LogA "OK" "Undo journal saved: $(Split-Path $f -Leaf) ($($global:Journal.Count) change(s))"
    }
}
function Restore-Journal([string]$File) {
    $entries = @(Get-Content $File -Raw | ConvertFrom-Json)
    [array]::Reverse($entries)
    foreach ($e in $entries) {
        try {
            if ($e.Kind -eq "Svc") {
                Set-Service $e.Name -StartupType $e.StartType -ErrorAction Stop
                if ($e.Running) { Start-Service $e.Name -ErrorAction SilentlyContinue }
                LogA "OK" "Restored service $($e.Name) ($($e.StartType))"
            } elseif ($e.RemoveKey) {
                if (Test-Path $e.RemoveKey) { Remove-Item $e.RemoveKey -Recurse -Force -ErrorAction Stop }
                LogA "OK" "Removed key $($e.RemoveKey)"
            } elseif (-not $e.KeyExisted) {
                if (Test-Path $e.Path) { Remove-Item $e.Path -Recurse -Force -ErrorAction Stop }
                LogA "OK" "Removed key $($e.Path)"
            } elseif ($e.Existed) {
                $v = $e.Old
                if ($e.OldType -eq "Binary") { $v = [byte[]]$v }
                Set-ItemProperty -Path $e.Path -Name $e.Name -Value $v -Type $e.OldType -ErrorAction Stop
                LogA "OK" "Restored $($e.Path)\$($e.Name)"
            } else {
                Remove-ItemProperty -Path $e.Path -Name $e.Name -ErrorAction SilentlyContinue
                LogA "OK" "Removed value $($e.Path)\$($e.Name)"
            }
        } catch { LogA "ERR" "Undo failed for $($e.Path)$($e.Name): $($_.Exception.Message)" }
    }
    Rename-Item $File ($File + ".reverted") -Force -ErrorAction SilentlyContinue
}
function Restart-Shell {
    Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 2
    if (-not (Get-Process explorer -ErrorAction SilentlyContinue)) { Start-Process explorer.exe }
}
'@

function Start-AsyncTask([scriptblock]$ScriptBlock, [hashtable]$Params = @{}) {
    $runspace = [runspacefactory]::CreateRunspace()
    $runspace.ApartmentState = "STA"
    $runspace.ThreadOptions  = "ReuseThread"
    $runspace.Open()
    $runspace.SessionStateProxy.SetVariable("window", $window)
    $runspace.SessionStateProxy.SetVariable("controls", $controls)
    $runspace.SessionStateProxy.SetVariable("BackupDir", $BackupDir)
    $runspace.SessionStateProxy.SetVariable("RepoStateFile", $RepoStateFile)
    $runspace.SessionStateProxy.SetVariable("RepoOwner", $RepoOwner)
    $runspace.SessionStateProxy.SetVariable("RepoName", $RepoName)

    $init = [powershell]::Create()
    $init.Runspace = $runspace
    $init.AddScript($AsyncPrelude) | Out-Null
    $init.Invoke() | Out-Null
    $init.Dispose()

    $ps = [powershell]::Create()
    $ps.Runspace = $runspace
    $ps.AddScript($ScriptBlock) | Out-Null
    $ps.AddArgument($Params) | Out-Null
    $ps.BeginInvoke() | Out-Null
}

# --- Auto-Check 1: GitHub Push Checker (mydayline/Windows-Debloater) ---
function Invoke-GitHubPushCheckAsync([bool]$SwitchToLogs = $false) {
    if ($SwitchToLogs) { Show-Tab "Logs" }
    Start-AsyncTask -ScriptBlock {
        function LogA($lvl, $msg) {
            $ts = Get-Date -Format "HH:mm:ss"
            $window.Dispatcher.Invoke([action]{ $controls.TxtLog.AppendText("[$ts] [$lvl] $msg`r`n"); $controls.TxtLog.ScrollToEnd(); $controls.StatusText.Text = $msg })
        }
        $headers = @{ "User-Agent" = "Win11DebloatMinimal-Dayline"; "Accept" = "application/vnd.github+json" }
        $urls = @(
            "https://api.github.com/repos/$RepoOwner/$RepoName/commits/main",
            "https://api.github.com/repos/$RepoOwner/$RepoName/branches/main"
        )
        $latestSha = $null; $commitMsg = ""; $pushedAt = ""
        foreach ($u in $urls) {
            try {
                $res = Invoke-RestMethod -Uri $u -Headers $headers -TimeoutSec 10 -ErrorAction Stop
                $latestSha = if ($res.sha) { $res.sha } elseif ($res.commit.sha) { $res.commit.sha } else { $null }
                $commitObj = if ($res.commit.message) { $res.commit } else { $res.commit.commit }
                $commitMsg = ($commitObj.message -split "`n")[0]
                $pushedAt  = if ($commitObj.author.date) { $commitObj.author.date } else { "" }
                if ($latestSha) { break }
            } catch { }
        }
        if (-not $latestSha) {
            $window.Dispatcher.Invoke([action]{
                $controls.CardRepoSha.Text = "Offline / Private"
                $controls.SidebarRepoStatus.Text = "Repo: Check failed"
            })
            LogA "WARN" "Could not fetch latest commit for $RepoOwner/$RepoName (check network or repo visibility)."
            return
        }

        $shortSha = $latestSha.Substring(0, 7)
        $prevSha = $null
        if (Test-Path $RepoStateFile) {
            try { $prevSha = (Get-Content $RepoStateFile -Raw | ConvertFrom-Json).last_sha } catch { }
        }
        $isNewPush = ($prevSha -and ($prevSha -ne $latestSha))
        @{ last_sha=$latestSha; checked_at=(Get-Date -Format "o"); message=$commitMsg; date=$pushedAt } |
            ConvertTo-Json | Set-Content -Path $RepoStateFile -Encoding UTF8

        $window.Dispatcher.Invoke([action]{
            $controls.CardRepoSha.Text = if ($isNewPush) { "NEW $shortSha" } else { $shortSha }
            $controls.CardRepoMeta.Text = if ($commitMsg) { $commitMsg } else { "$RepoOwner/$RepoName" }
            $controls.SidebarRepoStatus.Text = if ($isNewPush) { "Repo: New push ($shortSha)" } else { "Repo: Up to date ($shortSha)" }
        })
        if ($isNewPush) {
            LogA "WARN" "New GitHub push detected on $RepoOwner/$RepoName ($shortSha): $commitMsg"
        } else {
            LogA "OK" "GitHub check ($RepoOwner/$RepoName): $shortSha - $commitMsg"
        }
    }
}

# --- Auto-Check 2: Installed Winget App Updates ---
function Invoke-WingetUpdateCheckAsync([bool]$SwitchToLogs = $false) {
    if ($SwitchToLogs) { Show-Tab "Logs" }
    Start-AsyncTask -ScriptBlock {
        function LogA($lvl, $msg) {
            $ts = Get-Date -Format "HH:mm:ss"
            $window.Dispatcher.Invoke([action]{ $controls.TxtLog.AppendText("[$ts] [$lvl] $msg`r`n"); $controls.TxtLog.ScrollToEnd(); $controls.StatusText.Text = $msg })
        }
        $window.Dispatcher.Invoke([action]{ $controls.StatusProgress.Visibility="Visible"; $controls.StatusProgress.IsIndeterminate=$true })
        LogA "INFO" "Checking for updates across installed Winget apps..."
        try {
            $raw = winget upgrade --accept-source-agreements 2>&1 | Out-String
            $lines = $raw -split "`r?`n" | Where-Object { $_ -match '\S' }
            $sep = -1
            for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match '^-{5,}\s*$') { $sep = $i; break } }
            $updates = @()
            if ($sep -ge 0 -and ($sep + 1) -le ($lines.Count - 1)) {
                $updates = @($lines[($sep + 1)..($lines.Count - 1)] | Where-Object { $_ -match '\S+\s{2,}\S+' -and $_ -notmatch 'upgrades? available|explicit targeting' })
            }
            if ($updates.Count -gt 0) {
                LogA "WARN" "Found $($updates.Count) app update(s) available:"
                foreach ($u in $updates) { LogA "INFO" "  $($u.Trim())" }
            } else {
                LogA "OK" "All Winget-tracked apps appear up to date (or winget returned no pending upgrades)."
            }
        } catch {
            LogA "ERR" "Winget update check failed: $($_.Exception.Message)"
        }
        $window.Dispatcher.Invoke([action]{ $controls.StatusProgress.Visibility="Collapsed"; $controls.StatusText.Text="Update check complete." })
    }
}

# --- Core Engine Actions ---
function Export-RegBackups {
    $ts = Get-Date -Format "yyyyMMdd_HHmmss"
    $keys = @(
        "HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection",
        "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI",
        "HKLM\SOFTWARE\Policies\Microsoft\Windows\GameDVR",
        "HKCU\Software\Policies\Microsoft\Windows\WindowsCopilot",
        "HKCU\Software\Microsoft\Windows\CurrentVersion\Search",
        "HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager",
        "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced",
        "HKCU\System\GameConfigStore"
    )
    $n = 0
    foreach ($k in $keys) {
        $null = reg.exe query $k 2>$null
        if ($LASTEXITCODE -ne 0) { continue }
        $safeName = ($k -replace '[\\:]', '_')
        $null = reg.exe export $k (Join-Path $BackupDir "${safeName}_${ts}.reg") /y 2>$null
        if ($LASTEXITCODE -eq 0) { $n++ }
    }
    Write-Log "OK" "Exported $n .reg backup(s) to $BackupDir"
}

# --- Button Handlers ---
$controls.BtnCheckRepo.Add_Click({ Invoke-GitHubPushCheckAsync -SwitchToLogs $true })
$controls.BtnCheckUpdates.Add_Click({ Invoke-WingetUpdateCheckAsync -SwitchToLogs $true })
$controls.BtnQuickCheckUpdates.Add_Click({ Invoke-WingetUpdateCheckAsync -SwitchToLogs $true })
$controls.TxtAppSearch.Add_TextChanged({ Filter-AppList -filter $controls.TxtAppSearch.Text })
$controls.BtnAppsSelectDefault.Add_Click({ foreach ($cb in $AppCheckboxes) { $cb.IsChecked = $cb.Tag.Default } })
$controls.BtnAppsClear.Add_Click({ foreach ($cb in $AppCheckboxes) { $cb.IsChecked = $false } })
$controls.BtnClearLog.Add_Click({ $controls.TxtLog.Clear() })
$controls.BtnOpenBackups.Add_Click({ Start-Process explorer.exe $BackupDir })

$controls.BtnUpdateAllWinget.Add_Click({
    Show-Tab "Logs"
    Start-AsyncTask -ScriptBlock {
        function LogA($lvl, $msg) {
            $ts = Get-Date -Format "HH:mm:ss"
            $window.Dispatcher.Invoke([action]{ $controls.TxtLog.AppendText("[$ts] [$lvl] $msg`r`n"); $controls.TxtLog.ScrollToEnd(); $controls.StatusText.Text = $msg })
        }
        $window.Dispatcher.Invoke([action]{ $controls.StatusProgress.Visibility="Visible"; $controls.StatusProgress.IsIndeterminate=$true })
        LogA "INFO" "Running silent upgrade for all installed Winget apps..."
        try {
            $null = winget upgrade --all --silent --accept-package-agreements --accept-source-agreements 2>&1 | Out-String
            LogA "OK" "Winget upgrade-all finished (exit code $LASTEXITCODE)."
        } catch {
            LogA "ERR" "Winget upgrade-all failed: $($_.Exception.Message)"
        }
        $window.Dispatcher.Invoke([action]{ $controls.StatusProgress.Visibility="Collapsed"; $controls.StatusText.Text="All app updates processed." })
    }
})

$controls.BtnCreateRestore.Add_Click({
    Show-Tab "Logs"
    Start-AsyncTask -ScriptBlock {
        function LogA($lvl, $msg) {
            $ts = Get-Date -Format "HH:mm:ss"
            $window.Dispatcher.Invoke([action]{ $controls.TxtLog.AppendText("[$ts] [$lvl] $msg`r`n"); $controls.TxtLog.ScrollToEnd(); $controls.StatusText.Text = $msg })
        }
        $window.Dispatcher.Invoke([action]{ $controls.StatusProgress.Visibility="Visible"; $controls.StatusProgress.IsIndeterminate=$true })
        LogA "INFO" "Attempting to create System Restore Point..."
        try {
            Enable-ComputerRestore -Drive "C:\" -ErrorAction SilentlyContinue
            Checkpoint-Computer -Description "Win11DebloatMinimal Pre-Tweak" -RestorePointType "MODIFY_SETTINGS" -ErrorAction Stop
            LogA "OK" "System Restore Point created successfully."
        } catch {
            LogA "WARN" "Restore Point skipped: $($_.Exception.Message)"
        }
        $window.Dispatcher.Invoke([action]{ $controls.StatusProgress.Visibility="Collapsed"; $controls.StatusText.Text="Done." })
    }
})

function Invoke-UndoAsync([bool]$All) {
    $journals = @(Get-ChildItem -Path $BackupDir -Filter "undo_*.json" -ErrorAction SilentlyContinue | Sort-Object Name -Descending)
    Show-Tab "Logs"
    if ($journals.Count -eq 0) { Write-Log "WARN" "No undo journals found in $BackupDir (nothing to revert)."; return }
    if ($All) {
        $ans = [System.Windows.MessageBox]::Show("Revert ALL $($journals.Count) recorded change set(s)?", "Revert All", "YesNo", "Warning")
        if ($ans -ne "Yes") { return }
    }
    $take = if ($All) { $journals } else { @($journals[0]) }
    Start-AsyncTask -Params @{ Files = @($take | ForEach-Object { $_.FullName }) } -ScriptBlock {
        param($P)
        Busy $true
        foreach ($f in $P.Files) { LogA "INFO" "Reverting $(Split-Path $f -Leaf)..."; Restore-Journal $f }
        Restart-Shell
        LogA "OK" "Revert complete. Explorer restarted."
        Busy $false "Revert complete."
    }
}
$controls.BtnRevertBackup.Add_Click({ Invoke-UndoAsync $false })
$controls.BtnPresetRevertAll.Add_Click({ Invoke-UndoAsync $true })

$controls.BtnRemoveApps.Add_Click({
    $selected = @($AppCheckboxes | Where-Object { $_.IsChecked -eq $true } | ForEach-Object { $_.Tag })
    if ($selected.Count -eq 0) { Write-Log "WARN" "No apps selected."; return }
    $doRestore = [bool]$controls.ChkRestorePoint.IsChecked
    Show-Tab "Logs"

    Start-AsyncTask -Params @{ Items=$selected; DoRP=$doRestore } -ScriptBlock {
        param($P)
        $Items = $P.Items; $DoRP = $P.DoRP
        $window.Dispatcher.Invoke([action]{ $controls.StatusProgress.Visibility="Visible"; $controls.StatusProgress.IsIndeterminate=$true })
        if ($DoRP) {
            try { Checkpoint-Computer -Description "Win11DebloatMinimal Apps" -RestorePointType "MODIFY_SETTINGS" -ErrorAction Stop; LogA "OK" "Restore point created." }
            catch { LogA "WARN" "Restore point skipped: $($_.Exception.Message)" }
        }
        foreach ($app in $Items) {
            try {
                $pkgs = Get-AppxPackage -Name "*$($app.Package)*" -AllUsers -ErrorAction SilentlyContinue
                if ($pkgs) {
                    Get-AppxProvisionedPackage -Online | Where-Object { $_.PackageName -like "*$($app.Package)*" } | Remove-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue | Out-Null
                    $pkgs | Remove-AppxPackage -AllUsers -ErrorAction Stop
                    LogA "OK" "Removed $($app.Name) ($($app.Package))"
                } else {
                    LogA "INFO" "Already absent: $($app.Name)"
                }
            } catch {
                LogA "ERR" "Failed $($app.Name): $($_.Exception.Message)"
            }
        }
        $window.Dispatcher.Invoke([action]{ $controls.StatusProgress.Visibility="Collapsed"; $controls.StatusText.Text="App debloat complete." })
    }
})

$controls.BtnApplyTweaks.Add_Click({
    $opts = @{
        Telemetry      = [bool]$controls.TwkTelemetry.IsChecked
        BingSearch     = [bool]$controls.TwkBingSearch.IsChecked
        Copilot        = [bool]$controls.TwkCopilot.IsChecked
        Tips           = [bool]$controls.TwkTips.IsChecked
        ClassicMenu    = [bool]$controls.TwkClassicMenu.IsChecked
        FileExt        = [bool]$controls.TwkFileExt.IsChecked
        HiddenFiles    = [bool]$controls.TwkHiddenFiles.IsChecked
        TaskbarLeft    = [bool]$controls.TwkTaskbarLeft.IsChecked
        EndTask        = [bool]$controls.TwkEndTask.IsChecked
        GameDVR        = [bool]$controls.TwkGameDVR.IsChecked
        RestartExp     = [bool]$controls.TwkRestartExplorer.IsChecked
        DoRP           = [bool]$controls.ChkRestorePoint.IsChecked
    }
    Export-RegBackups
    Show-Tab "Logs"

    Start-AsyncTask -Params @{ O=$opts } -ScriptBlock {
        param($P)
        $O = $P.O
        function Step([string]$Name, [scriptblock]$Do) {
            try { & $Do; LogA "OK" $Name } catch { LogA "ERR" "$Name failed: $($_.Exception.Message)" }
        }
        Busy $true

        if ($O.DoRP) {
            try { Enable-ComputerRestore -Drive "C:\" -ErrorAction SilentlyContinue; Checkpoint-Computer -Description "Win11DebloatMinimal Tweaks" -RestorePointType "MODIFY_SETTINGS" -ErrorAction Stop; LogA "OK" "Restore point created." }
            catch { LogA "WARN" "Restore point skipped: $($_.Exception.Message)" }
        }
        $adv = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced"
        try {
            if ($O.Telemetry) { Step "Telemetry disabled (policy AllowTelemetry=0, DiagTrack off)" {
                Set-RegJ "HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection" "AllowTelemetry" 0
                Set-ServiceJ "DiagTrack" } }
            if ($O.BingSearch) { Step "Bing web search in Start disabled" {
                $p = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Search"
                Set-RegJ $p "BingSearchEnabled" 0
                Set-RegJ $p "CortanaConsent" 0
                Set-RegJ "HKCU:\Software\Policies\Microsoft\Windows\Explorer" "DisableSearchBoxSuggestions" 1 } }
            if ($O.Copilot) { Step "Windows Copilot & Recall AI policies disabled" {
                Set-RegJ "HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot" "TurnOffWindowsCopilot" 1
                Set-RegJ "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI" "DisableAIDataAnalysis" 1 } }
            if ($O.Tips) { Step "Start menu suggestions disabled" {
                $p = "HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager"
                Set-RegJ $p "SystemPaneSuggestionsEnabled" 0
                Set-RegJ $p "SubscribedContent-338388Enabled" 0 } }
            if ($O.ClassicMenu) { Step "Classic right-click context menu enabled" {
                Set-RegJ "HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32" "(Default)" "" "String" "HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}" } }
            if ($O.FileExt) { Step "File extensions shown" { Set-RegJ $adv "HideFileExt" 0 } }
            if ($O.HiddenFiles) { Step "Hidden files shown" { Set-RegJ $adv "Hidden" 1 } }
            if ($O.TaskbarLeft) { Step "Taskbar aligned left" { Set-RegJ $adv "TaskbarAl" 0 } }
            if ($O.EndTask) { Step "Taskbar 'End Task' enabled" { Set-RegJ "$adv\TaskbarDeveloperSettings" "TaskbarEndTask" 1 } }
            if ($O.GameDVR) { Step "Xbox GameDVR disabled" {
                Set-RegJ "HKCU:\System\GameConfigStore" "GameDVR_Enabled" 0
                Set-RegJ "HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR" "AllowGameDVR" 0 } }
        } finally {
            Save-Journal
        }
        if ($O.RestartExp) { Step "Windows Explorer restarted" { Restart-Shell } }
        Busy $false "Selected tweaks processed."
    }
})

$controls.BtnInstallWinget.Add_Click({
    $selected = @($WingetCheckboxes | Where-Object { $_.IsChecked -eq $true } | ForEach-Object { $_.Tag })
    if ($selected.Count -eq 0) { Write-Log "WARN" "No Winget apps selected."; return }
    Show-Tab "Logs"

    Start-AsyncTask -Params @{ Apps=$selected } -ScriptBlock {
        param($P)
        $Apps = $P.Apps
        $window.Dispatcher.Invoke([action]{ $controls.StatusProgress.Visibility="Visible"; $controls.StatusProgress.IsIndeterminate=$true })
        foreach ($a in $Apps) {
            LogA "INFO" "Installing $($a.Name) ($($a.Pkg))..."
            try {
                $null = winget install --id $a.Pkg -e --silent --accept-package-agreements --accept-source-agreements 2>&1 | Out-String
                if ($LASTEXITCODE -eq 0) { LogA "OK" "Installed $($a.Name)." }
                else { LogA "WARN" "$($a.Name) exit code $LASTEXITCODE" }
            } catch {
                LogA "ERR" "Winget error for $($a.Name): $($_.Exception.Message)"
            }
        }
        $window.Dispatcher.Invoke([action]{ $controls.StatusProgress.Visibility="Collapsed"; $controls.StatusText.Text="Winget installs complete." })
    }
})

# --- 1-Click Presets (every tweak box is set explicitly) ---
function Invoke-Preset([hashtable]$On) {
    $map = @{
        Telemetry=$controls.TwkTelemetry; BingSearch=$controls.TwkBingSearch; Copilot=$controls.TwkCopilot; Tips=$controls.TwkTips
        ClassicMenu=$controls.TwkClassicMenu; FileExt=$controls.TwkFileExt; HiddenFiles=$controls.TwkHiddenFiles
        TaskbarLeft=$controls.TwkTaskbarLeft; EndTask=$controls.TwkEndTask; GameDVR=$controls.TwkGameDVR
    }
    foreach ($k in $map.Keys) { $map[$k].IsChecked = [bool]$On[$k] }
    $controls.BtnApplyTweaks.RaiseEvent((New-Object Windows.RoutedEventArgs([Windows.Controls.Primitives.ButtonBase]::ClickEvent)))
}
$controls.BtnPresetMinimal.Add_Click({  Invoke-Preset @{ Telemetry=$true; BingSearch=$true; Copilot=$true; Tips=$true } })
$controls.BtnPresetBalanced.Add_Click({ Invoke-Preset @{ Telemetry=$true; BingSearch=$true; Copilot=$true; Tips=$true; ClassicMenu=$true; FileExt=$true; HiddenFiles=$true; EndTask=$true } })
$controls.BtnPresetGaming.Add_Click({   Invoke-Preset @{ Telemetry=$true; BingSearch=$true; Copilot=$true; Tips=$true; GameDVR=$true; EndTask=$true } })

# --- Startup Auto-Checks & Show ---
Write-Log "OK" "Win11DebloatMinimal (Dayline Utility) ready. Windows Build $buildNum ($dispVer)."
$window.Add_ContentRendered({
    Invoke-GitHubPushCheckAsync -SwitchToLogs $false
    if ($controls.ChkAutoCheckUpdates.IsChecked) {
        Invoke-WingetUpdateCheckAsync -SwitchToLogs $false
    }
})
$window.ShowDialog() | Out-Null