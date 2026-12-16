#requires -Version 5.1
<#
.SYNOPSIS
 PC Diagnostic V2 - công cụ chẩn đoán chỉ đọc Windows 10/11.
.DESCRIPTION
 Không thay đổi Windows, chỉ tạo báo cáo TXT/JSON. Không tải phần mềm.
 Mặc định kiểm tra ICMP gateway nội bộ; InternetTest mới ping 1.1.1.1.
#>
[CmdletBinding()]
param(
 [ValidateRange(15,900)][int]$DurationSeconds=60,
 [ValidateRange(2,15)][int]$IntervalSeconds=5,
 [ValidateSet('Idle','Normal','Load')][string]$Mode='Normal',
 [ValidateSet('General','Gaming','Office','Coding','Creative','Streaming','LocalAI','Battery')][string]$Purpose='General',
 [ValidateRange(1,30)][int]$EventDays=7,
 [string]$OutputDirectory='',
 [switch]$InternetTest,[switch]$SkipPing,[switch]$HideAppNames
)
$ErrorActionPreference='Stop'
if ($env:OS -ne 'Windows_NT') { throw 'Chỉ hỗ trợ Windows.' }
$issues=New-Object 'System.Collections.Generic.List[object]'
$coverage=New-Object 'System.Collections.Generic.List[object]'
function Step($t){ Write-Host ("[PC Diagnostic] "+$t) -ForegroundColor Cyan }
function Cover($name,$state,$note){ $coverage.Add([pscustomobject]@{HangMuc=$name;TrangThai=$state;GhiChu=$note}) }
function Warn($level,$name,$evidence,$next){ $issues.Add([pscustomobject]@{Muc=$level;HangMuc=$name;BangChung=$evidence;KiemTraTiep=$next}) }
function Read-Data($name,[scriptblock]$query){
 try{
  $r=@(& $query)
  if($r.Count){Cover $name 'Đã đọc' 'Trường null là dữ liệu chưa có.'}
  else{Cover $name 'Không có dữ liệu' 'Không có bản ghi hoặc không được hỗ trợ.'}
  $r
 }catch{Cover $name 'Không đọc được' ('Thiếu quyền/provider hoặc lỗi: '+$_.Exception.GetType().Name)}
}
function Cim($class,$ns='root/cimv2',$filter=''){
 $p=@{ClassName=$class;Namespace=$ns;OperationTimeoutSec=8;ErrorAction='Stop'}
 if($filter){$p.Filter=$filter}
 Get-CimInstance @p
}
function Num($x){if($null -ne $x -and [string]$x -ne ''){try{$v=[double]$x;if(![double]::IsNaN($v) -and ![double]::IsInfinity($v)){[math]::Round($v,2)}}catch{}}}
function GiB($x){if($null -ne $x){Num ($x/1GB)}}
function Pct($a,$b){if($null -ne $a -and $b -gt 0){Num (100.0*$a/$b)}}
function Clamp($x){if($null -ne $x){Num ([math]::Max(0,[math]::Min(100,[double]$x)))}}
function Safe($name){
 if($null -eq $name){return}
 $s=[string]$name
 $s=$s -replace '(?i)[A-Z]:\\[^\r\n]+','[duong-dan-an]' -replace '\\\\[^\r\n]+','[duong-dan-an]' -replace '[\w.+-]+@[\w.-]+\.[A-Za-z]{2,}','[email-an]'
 foreach($v in @($env:USERNAME,$env:COMPUTERNAME)){if($v -and $v.Length -ge 3){$s=$s -replace ([regex]::Escape($v)),'[an]'}}
 if($s.Length -gt 160){$s=$s.Substring(0,160)}
 $s
}
function AppName($s){if($HideAppNames){'[an]'}else{Safe $s}}
function Stat($values){
 $a=@($values | Where-Object {$null -ne $_})
 if(!$a.Count){return [pscustomobject]@{SoMau=0;TrungBinh=$null;Min=$null;Max=$null}}
 $m=$a | Measure-Object -Average -Minimum -Maximum
 [pscustomobject]@{SoMau=$a.Count;TrungBinh=(Num $m.Average);Min=(Num $m.Minimum);Max=(Num $m.Maximum)}
}
$admin=$false
try{$id=[Security.Principal.WindowsIdentity]::GetCurrent();$admin=([Security.Principal.WindowsPrincipal]::new($id)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)}catch{}
$rpt=[ordered]@{PhienBan='2.0.1';ThoiDiem=(Get-Date -Format 'yyyy-MM-ddTHH:mm:ssK');MucDich=$Purpose;CheDoDo=$Mode;Administrator=$admin;GhiChu='Chỉ đọc, không tự tải lên hoặc thay đổi Windows. Ngưỡng tham khảo, không phải kết luận lỗi.'}
Write-Host 'PC DIAGNOSTIC V2 | Chẩn đoán Windows' -ForegroundColor Green
if(!$admin){Write-Host 'Không có Administrator; một số chỉ số có thể thiếu.' -ForegroundColor Yellow}
Step '1/8 - Phần cứng và Windows'
$os=@(Read-Data 'Windows' {Cim Win32_OperatingSystem}) | Select-Object -First 1
$cs=@(Read-Data 'Máy tính' {Cim Win32_ComputerSystem}) | Select-Object -First 1
$cpu=@(Read-Data 'CPU' {Cim Win32_Processor | ForEach-Object {[pscustomobject]@{Model=(Safe $_.Name);Nhan=$_.NumberOfCores;Luong=$_.NumberOfLogicalProcessors;MaxClockMHz=$_.MaxClockSpeed}}})
$ram=@(Read-Data 'RAM' {Cim Win32_PhysicalMemory | ForEach-Object {[pscustomobject]@{Hang=(Safe $_.Manufacturer);GiB=(GiB $_.Capacity);Speed=$_.Speed;ConfiguredSpeed=$_.ConfiguredClockSpeed;PartNumber=(Safe $_.PartNumber)}}})
$gpu=@(Read-Data 'GPU' {Cim Win32_VideoController | ForEach-Object {[pscustomobject]@{Model=(Safe $_.Name);Driver=$_.DriverVersion;DriverDate=$_.DriverDate;Width=$_.CurrentHorizontalResolution;Height=$_.CurrentVerticalResolution;RefreshHz=$_.CurrentRefreshRate;ErrorCode=$_.ConfigManagerErrorCode}}})
$board=@(Read-Data 'Mainboard' {Cim Win32_BaseBoard | ForEach-Object {[pscustomobject]@{Manufacturer=(Safe $_.Manufacturer);Product=(Safe $_.Product)}}})
$bios=@(Read-Data 'BIOS' {Cim Win32_BIOS | ForEach-Object {[pscustomobject]@{Manufacturer=(Safe $_.Manufacturer);SMBIOSBIOSVersion=(Safe $_.SMBIOSBIOSVersion);ReleaseDate=$_.ReleaseDate}}})
$power=@(Read-Data 'Power plan' {$x=& "$env:SystemRoot\System32\powercfg.exe" /getactivescheme 2>$null;if($LASTEXITCODE -ne 0){throw 'powercfg'};$x | ForEach-Object {Safe $_}})
$windowsInfo=$null
$machineInfo=$null
if($os){
 $uptime=$null
 if($os.LastBootUpTime){$uptime=Num (((Get-Date)-$os.LastBootUpTime).TotalHours)}
 $windowsInfo=[ordered]@{Edition=$os.Caption;Version=$os.Version;Build=$os.BuildNumber;Architecture=$os.OSArchitecture;UptimeHours=$uptime}
}
if($cs){
 $machineInfo=[ordered]@{Hang=(Safe $cs.Manufacturer);Model=(Safe $cs.Model);RAMGiB=(GiB $cs.TotalPhysicalMemory);LogicalCPU=$cs.NumberOfLogicalProcessors;PCSystemType=$cs.PCSystemType}
}
$rpt['CauHinh']=[ordered]@{
 Windows=$windowsInfo
 May=$machineInfo
 CPU=$cpu;RAM=$ram;GPU=$gpu;Mainboard=$board;BIOS=$bios;PowerPlan=$power
 GhiChu='Không xác nhận dual channel. Không dùng AdapterRAM 32-bit để kết luận VRAM.'
}
Step '2/8 - Lưu trữ'
$disks=@(Read-Data 'Ổ đĩa vật lý' {
 Get-PhysicalDisk | ForEach-Object {
  $d=$_;$c=$null
  try{$c=Get-StorageReliabilityCounter -PhysicalDisk $d -ErrorAction Stop | Select-Object -First 1}catch{}
  [pscustomobject]@{Model=(Safe $d.FriendlyName);MediaType=[string]$d.MediaType;BusType=[string]$d.BusType;SizeGiB=(GiB $d.Size);Health=[string]$d.HealthStatus;Operational=(@($d.OperationalStatus)-join ', ');ReliabilityAvailable=($null -ne $c);TemperatureC=if($c -and $c.Temperature -gt 0 -and $c.Temperature -lt 150){Num $c.Temperature};WearPct=if($c){Num $c.Wear};PowerOnHours=if($c){Num $c.PowerOnHours};ReadErrorsUncorrected=if($c){Num $c.ReadErrorsUncorrected};WriteErrorsUncorrected=if($c){Num $c.WriteErrorsUncorrected}}
 }
})
$vol=@(Read-Data 'Phân vùng' {Cim Win32_LogicalDisk 'root/cimv2' 'DriveType=3' | ForEach-Object {[pscustomobject]@{Drive=$_.DeviceID;FileSystem=$_.FileSystem;TotalGiB=(GiB $_.Size);FreeGiB=(GiB $_.FreeSpace);FreePct=(Pct $_.FreeSpace $_.Size)}}})
$trim=@(Read-Data 'TRIM' {$x=& "$env:SystemRoot\System32\fsutil.exe" behavior query DisableDeleteNotify 2>$null;if($LASTEXITCODE -ne 0){throw 'fsutil'};$x})
$rpt['LuuTru']=[ordered]@{Disks=$disks;Volumes=$vol;TRIM=$trim;GhiChu='Reliability có thể thiếu hoặc trả 0 do firmware; không thay thế SMART đầy đủ. TRIM chỉ là chính sách Windows.'}
foreach($d in $disks){
 if($d.Health -in @('Warning','Unhealthy')){Warn 'Ưu tiên cao' 'Ổ đĩa' "$($d.Model): $($d.Health)" 'Sao lưu dữ liệu; kiểm tra bằng công cụ hãng.'}
 if($d.ReadErrorsUncorrected -gt 0 -or $d.WriteErrorsUncorrected -gt 0){Warn 'Cần kiểm tra' 'Lỗi ổ đĩa' "$($d.Model): có lỗi không sửa được." 'Sao lưu, đối chiếu SMART và lịch sử.'}
 if($null -ne $d.WearPct -and $d.WearPct -ge 90){Warn 'Cần kiểm tra' 'Hao mòn' "$($d.Model): Wear=$($d.WearPct)%" 'Xác minh bộ đếm theo hãng.'}
}
foreach($v in $vol){
 if($null -eq $v.FreePct){continue}
 if($v.FreePct -lt 10){Warn 'Ưu tiên cao' 'Dung lượng' "$($v.Drive) còn $($v.FreePct)%" 'Kiểm tra file lớn, giải phóng dung lượng có chọn lọc.'}
 elseif($v.FreePct -lt 20){Warn 'Theo dõi' 'Dung lượng' "$($v.Drive) còn $($v.FreePct)%" 'Theo dõi dung lượng cho cập nhật và cache.'}
}
Step '3/8 - Driver, startup, Event Log'
$drivers=@(Read-Data 'Driver chính' {Cim Win32_PnPSignedDriver | Where-Object {$_.DeviceClass -in @('DISPLAY','NET','HDC','SCSIADAPTER','MEDIA','SYSTEM')} | ForEach-Object {[pscustomobject]@{Class=$_.DeviceClass;Name=(Safe $_.DeviceName);Provider=(Safe $_.DriverProviderName);Version=$_.DriverVersion;Date=$_.DriverDate;Signed=$_.IsSigned}} | Sort-Object Class,Name})
$pnp=@(Read-Data 'Thiết bị lỗi' {Cim Win32_PnPEntity 'root/cimv2' 'ConfigManagerErrorCode <> 0' | Group-Object PNPClass,ConfigManagerErrorCode | ForEach-Object {[pscustomobject]@{ClassCode=$_.Name;Count=$_.Count}}})
foreach($p in $pnp){Warn 'Cần kiểm tra' 'Device Manager' "$($p.ClassCode): $($p.Count) thiết bị" 'Mã 22 có thể do tắt có chủ ý; kiểm tra Device Manager.'}
$startup=@(Read-Data 'Startup WMI' {Cim Win32_StartupCommand | ForEach-Object {[pscustomobject]@{Name=(AppName $_.Name)}}})
$events=@()
foreach($log in @('System','Application')){
 try{
  $records=@(Get-WinEvent -FilterHashtable @{LogName=$log;StartTime=(Get-Date).AddDays(-$EventDays);Level=@(1,2,3)} -MaxEvents 1500 -ErrorAction Stop)
  Cover "Event Log $log" 'Đã đọc' "Tối đa 1500 sự kiện gần nhất trong $EventDays ngày; đọc $($records.Count)."
  $events+=@($records | Group-Object ProviderName,Id,Level | ForEach-Object {$e=$_.Group[0];[pscustomobject]@{Log=$log;Provider=(Safe $e.ProviderName);ID=$e.Id;Level=$e.Level;Count=$_.Count;Latest=$e.TimeCreated.ToString('yyyy-MM-dd HH:mm')}} | Sort-Object Count -Descending)
 }catch{
  if($_.FullyQualifiedErrorId -like 'NoMatchingEventsFound*'){Cover "Event Log $log" 'Đã đọc' 'Không có sự kiện phù hợp.'}
  else{Cover "Event Log $log" 'Không đọc được' 'Không truy cập hoặc truy vấn lỗi.'}
 }
}
foreach($e in $events){
 if($e.Log -eq 'System' -and (($e.Provider -eq 'Microsoft-Windows-Kernel-Power' -and $e.ID -eq 41) -or ($e.Provider -eq 'EventLog' -and $e.ID -eq 6008))){Warn 'Cần kiểm tra' 'Tắt máy bất thường' "$($e.Provider) ID $($e.ID): $($e.Count)" 'Hỏi về mất điện, treo hoặc BSOD; chưa xác định nguyên nhân.'}
 elseif($e.Log -eq 'System' -and ($e.Provider -eq 'Microsoft-Windows-WHEA-Logger' -or ($e.Provider -match '^(disk|storahci|stornvme|iaStor.*|Ntfs|Microsoft-Windows-Ntfs)$' -and $e.ID -in @(7,11,51,55,129,153,157)))){Warn 'Cần kiểm tra' 'Phần cứng/lưu trữ' "$($e.Provider) ID $($e.ID): $($e.Count)" 'Đối chiếu triệu chứng, driver, firmware, SMART.'}
}
$rpt['HeThong']=[ordered]@{Drivers=$drivers;DeviceErrors=$pnp;Startup=$startup;StartupCount=$startup.Count;EventDays=$EventDays;Events=$events;GhiChu='Startup WMI không đầy đủ và không xác nhận đang bật; không lưu command line hay nội dung event.'}
Step '4/8 - Mạng'
$adapters=@(Read-Data 'Card mạng' {Get-NetAdapter -Physical | ForEach-Object {[pscustomobject]@{Model=(Safe $_.InterfaceDescription);Status=[string]$_.Status;LinkSpeed=[string]$_.LinkSpeed}}})
function Ping-Probe($target,$label){
 $times=@();$ping=New-Object System.Net.NetworkInformation.Ping
 try{for($i=0;$i -lt 5;$i++){try{$p=$ping.Send($target,1000);if($p.Status -eq 'Success'){$times+=[double]$p.RoundtripTime}}catch{};if($i -lt 4){Start-Sleep -Milliseconds 200}}}finally{$ping.Dispose()}
 [pscustomobject]@{Target=$label;Sent=5;Received=$times.Count;LossPct=(Pct (5-$times.Count) 5);RTTms=(Stat $times)}
}
$probes=@()
if(!$SkipPing){
 $gw=@(Read-Data 'Gateway IPv4' {Get-NetRoute -AddressFamily IPv4 -DestinationPrefix '0.0.0.0/0' | Where-Object {$_.NextHop -and $_.NextHop -ne '0.0.0.0'} | Sort-Object RouteMetric | Select-Object -ExpandProperty NextHop -Unique -First 2})
 $j=0;foreach($g in $gw){$j++;$probes+=Ping-Probe $g "Gateway $j"}
 if($InternetTest){$probes+=Ping-Probe '1.1.1.1' 'Internet (1.1.1.1)'}
}else{Cover 'Ping' 'Bỏ qua' 'SkipPing'}
foreach($p in $probes){if($p.LossPct -gt 0){Warn 'Theo dõi' 'ICMP' "$($p.Target): nhận $($p.Received)/5" 'Ping lâu hơn khi có triệu chứng; ICMP có thể bị chặn.'}}
$rpt['Mang']=[ordered]@{Adapters=$adapters;Ping=$probes;GhiChu='Không lưu IP/MAC/gateway; LinkSpeed không phải tốc độ Internet. Không đo băng thông.'}
Step '5/8 - Pin và bảo mật'
$bat=@(Read-Data 'Pin Windows' {Cim Win32_Battery | Select-Object EstimatedChargeRemaining,BatteryStatus,DesignVoltage})
$design=@(Read-Data 'Pin thiết kế' {Cim BatteryStaticData 'root/wmi' | Select-Object InstanceName,DesignedCapacity})
$full=@(Read-Data 'Pin sạc đầy' {Cim BatteryFullChargedCapacity 'root/wmi' | Select-Object InstanceName,FullChargedCapacity})
$health=@()
foreach($b in $design){
 $m=$full | Where-Object {$_.InstanceName -eq $b.InstanceName} | Select-Object -First 1
 if($m -and $b.DesignedCapacity -gt 0 -and $m.FullChargedCapacity -gt 0 -and $b.DesignedCapacity -lt 1000000 -and $m.FullChargedCapacity -lt 1000000){
  $p=Pct $m.FullChargedCapacity $b.DesignedCapacity
  $health+=[pscustomobject]@{DesignCapacity=$b.DesignedCapacity;FullChargeCapacity=$m.FullChargedCapacity;HealthPct=$p}
  if($p -lt 70){Warn 'Cần kiểm tra' 'Pin' "Sạc đầy khoảng $p% thiết kế." 'Đối chiếu thời lượng và công cụ hãng.'}
 }
}
$rpt['Pin']=[ordered]@{Battery=$bat;Capacity=$health;GhiChu='Desktop hoặc firmware không hỗ trợ có thể không có dữ liệu. HealthPct là ước tính dung lượng.'}
$def=@(Read-Data 'Defender' {Get-MpComputerStatus | Select-Object AMRunningMode,AMServiceEnabled,AntivirusEnabled,RealTimeProtectionEnabled,AntivirusSignatureAge,AntivirusSignatureLastUpdated})
$av=@(Read-Data 'Security Center' {Cim AntiVirusProduct 'root/SecurityCenter2' | ForEach-Object {[pscustomobject]@{Name=(Safe $_.displayName);ProductState=$_.productState}}})
$fw=@(Read-Data 'Firewall' {Get-NetFirewallProfile -PolicyStore ActiveStore | Select-Object Name,Enabled})
$profiles=@(Read-Data 'Profile mạng' {Get-NetConnectionProfile | ForEach-Object {[string]$_.NetworkCategory} | Sort-Object -Unique})
$secure=@(Read-Data 'Secure Boot' {[bool](Confirm-SecureBootUEFI)})
foreach($f in $fw){if([string]$f.Enabled -eq 'False'){Warn 'Cần kiểm tra' 'Firewall' "Profile $($f.Name) báo tắt." 'Đối chiếu mạng đang dùng và firewall bên thứ ba.'}}
foreach($d in $def){
 if($d.RealTimeProtectionEnabled -eq $false){Warn 'Cần kiểm tra' 'Defender' 'Bảo vệ thời gian thực báo tắt.' 'Kiểm tra Windows Security; có thể đang dùng antivirus khác.'}
 if($null -ne $d.AntivirusSignatureAge -and $d.AntivirusSignatureAge -gt 7 -and $d.AntivirusEnabled -eq $true){Warn 'Theo dõi' 'Defender' "Chữ ký $($d.AntivirusSignatureAge) ngày." 'Kiểm tra cập nhật bảo mật.'}
}
$rpt['BaoMat']=[ordered]@{Defender=$def;SecurityCenter=$av;Firewall=$fw;NetworkCategories=$profiles;SecureBoot=$secure;GhiChu='ProductState là mã thô; không kết luận antivirus bên thứ ba. Không quét malware.'}
Step '6/8 - Cảm biến'
function Thermals {
 foreach($ns in @('root/LibreHardwareMonitor','root/OpenHardwareMonitor')){
  try{Cim Sensor $ns "SensorType='Temperature'" | Where-Object {$null -ne $_.Value -and $_.Value -gt -40 -and $_.Value -lt 150} | ForEach-Object {[pscustomobject]@{Source=$ns;Sensor=(Safe $_.Name);Celsius=(Num $_.Value)}}}catch{}
 }
 $paths=@()
 if($env:ProgramFiles){$paths+=(Join-Path $env:ProgramFiles 'NVIDIA Corporation\NVSMI\nvidia-smi.exe')}
 $paths+=(Join-Path $env:SystemRoot 'System32\nvidia-smi.exe')
 $exe=$paths | Where-Object {Test-Path -LiteralPath $_ -PathType Leaf} | Select-Object -First 1
 if($exe){try{
  $lines=@(& $exe '--query-gpu=index,name,temperature.gpu,memory.total,memory.used,utilization.gpu' '--format=csv,noheader,nounits' 2>$null)
  if($LASTEXITCODE -eq 0){foreach($line in $lines){$p=$line -split ',\s*';if($p.Count -eq 6){[pscustomobject]@{Source='NVIDIA-SMI';Sensor=('GPU '+$p[0]+' '+(Safe $p[1]));Celsius=(Num $p[2]);VRAMTotalMiB=(Num $p[3]);VRAMUsedMiB=(Num $p[4]);GPUUtilPct=(Num $p[5])}}}}
 }catch{}}
}
$tempStart=@(Thermals)
Step "7/8 - Đo hiệu suất $DurationSeconds giây ($Mode)"
if($Mode -eq 'Idle'){Write-Host 'Hạn chế thao tác; để nguyên ứng dụng nền.'}
elseif($Mode -eq 'Load'){Write-Host 'Chạy tác vụ gây lag; công cụ không tự stress test.'}
else{Write-Host 'Sử dụng máy như bình thường.'}
$disabled=@{}
function Metric($name,[scriptblock]$query){
 if($disabled.ContainsKey($name)){return}
 try{& $query}catch{$disabled[$name]=$true;Cover $name 'Không đọc được' 'Bộ đếm thiếu hoặc không truy cập được.'}
}
$procStart=@{}
Get-Process -ErrorAction SilentlyContinue | ForEach-Object {try{if($null -ne $_.CPU){$procStart[$_.Id]=@{Name=$_.ProcessName;CPU=[double]$_.CPU;Start=$_.StartTime.Ticks}}}catch{}}
$samples=New-Object 'System.Collections.Generic.List[object]'
$clock=[Diagnostics.Stopwatch]::StartNew()
$next=0.0
while($clock.Elapsed.TotalSeconds -lt $DurationSeconds){
 $t=Num $clock.Elapsed.TotalSeconds
 $c=@(Metric 'CPU counter' {Cim Win32_PerfFormattedData_PerfOS_Processor 'root/cimv2' "Name='_Total'"}) | Select-Object -First 1
 $m=@(Metric 'RAM counter' {Cim Win32_PerfFormattedData_PerfOS_Memory}) | Select-Object -First 1
 $d=@(Metric 'Disk counter' {Cim Win32_PerfFormattedData_PerfDisk_PhysicalDisk | Where-Object {$_.Name -ne '_Total'}})
 $g=@(Metric 'GPU engine counter' {Cim Win32_PerfFormattedData_GPUPerformanceCounters_GPUEngine})
 $a=@(Metric 'GPU memory counter' {Cim Win32_PerfFormattedData_GPUPerformanceCounters_GPUAdapterMemory})
 $ds=@($d | ForEach-Object {[pscustomobject]@{Disk=(Safe $_.Name);BusyPct=if($null -ne $_.PercentIdleTime){Clamp (100-[double]$_.PercentIdleTime)};ReadMiBs=if($null -ne $_.DiskReadBytesPersec){Num ($_.DiskReadBytesPersec/1MB)};WriteMiBs=if($null -ne $_.DiskWriteBytesPersec){Num ($_.DiskWriteBytesPersec/1MB)};Queue=(Num $_.CurrentDiskQueueLength)}})
 $engine=@($g | Where-Object {$_.Name -match '^pid_\d+_' -and $null -ne $_.UtilizationPercentage} | Group-Object {$_.Name -replace '^pid_\d+_',''} | ForEach-Object {Clamp (($_.Group | Measure-Object UtilizationPercentage -Sum).Sum)})
 $gp=$null;if($engine.Count){$gp=Num (($engine | Measure-Object -Maximum).Maximum)}
 $busy=@($ds | ForEach-Object {$_.BusyPct} | Where-Object {$null -ne $_})
 $dp=$null;if($busy.Count){$dp=Num (($busy|Measure-Object -Maximum).Maximum)}
 $rp=$null;if($m -and $os -and $os.TotalVisibleMemorySize -gt 0 -and $null -ne $m.AvailableBytes){$rp=Clamp (100-100.0*$m.AvailableBytes/($os.TotalVisibleMemorySize*1KB))}
 $vm=@($a | ForEach-Object {[pscustomobject]@{DedicatedMiB=if($null -ne $_.DedicatedUsage){Num ($_.DedicatedUsage/1MB)};SharedMiB=if($null -ne $_.SharedUsage){Num ($_.SharedUsage/1MB)}}})
 $samples.Add([pscustomobject]@{Second=$t;CPU=if($c){Clamp $c.PercentProcessorTime};RAMUsedPct=$rp;AvailableMiB=if($m -and $null -ne $m.AvailableBytes){Num ($m.AvailableBytes/1MB)};CommitPct=if($m){Num $m.PercentCommittedBytesInUse};PagesInputPerSec=if($m){Num $m.PagesInputPersec};MaxDiskBusyPct=$dp;Disks=$ds;BusiestGPUEnginePct=$gp;GPUMemory=$vm})
 $percent=[math]::Min(100,[int](100*$clock.Elapsed.TotalSeconds/$DurationSeconds))
 Write-Progress -Activity 'Đo tài nguyên' -Status "$percent% - $($samples.Count) mẫu" -PercentComplete $percent
 $next+=$IntervalSeconds
 if($next -lt $clock.Elapsed.TotalSeconds){$next=$clock.Elapsed.TotalSeconds}
 $wait=[math]::Min($DurationSeconds-$clock.Elapsed.TotalSeconds,$next-$clock.Elapsed.TotalSeconds)
 if($wait -gt 0){Start-Sleep -Milliseconds ([int]($wait*1000))}
}
$elapsed=$clock.Elapsed.TotalSeconds
Write-Progress -Activity 'Đo tài nguyên' -Completed
$logical=[Environment]::ProcessorCount
if($cs -and $cs.NumberOfLogicalProcessors -gt 0){$logical=$cs.NumberOfLogicalProcessors}
$processes=@(Get-Process -ErrorAction SilentlyContinue | ForEach-Object {
 try{
  $old=$procStart[$_.Id];$avg=$null
  if($old -and $old.Name -eq $_.ProcessName -and $old.Start -eq $_.StartTime.Ticks -and $null -ne $_.CPU -and $_.CPU -ge $old.CPU){$avg=Clamp (100*($_.CPU-$old.CPU)/($elapsed*$logical))}
  [pscustomobject]@{Name=(AppName $_.ProcessName);CPUAvgPct=$avg;WorkingSetMiB=(Num ($_.WorkingSet64/1MB));PrivateMiB=(Num ($_.PrivateMemorySize64/1MB))}
 }catch{}
})
$tempEnd=@(Thermals)
if(!$tempStart.Count -and !$tempEnd.Count){Cover 'Nhiệt CPU/GPU' 'Không có dữ liệu' 'Không có provider đang chạy hoặc NVIDIA-SMI truy cập được.'}
else{Cover 'Nhiệt CPU/GPU' 'Đã đọc' 'Chụp trước/sau; không phải nhiệt độ đỉnh.'}
$stats=[ordered]@{}
foreach($key in @('CPU','RAMUsedPct','AvailableMiB','CommitPct','PagesInputPerSec','MaxDiskBusyPct','BusiestGPUEnginePct')){
 $s=Stat @($samples | ForEach-Object {$_.$key});$stats[$key]=$s
 if($s.SoMau -eq 0){Cover "Mẫu $key" 'Không có dữ liệu' 'Không có mẫu hợp lệ.'}
 elseif($s.SoMau -lt 3){Cover "Mẫu $key" 'Ít mẫu' "$($s.SoMau) mẫu; không tự phân loại."}
 else{Cover "Mẫu $key" 'Đã đọc' "$($s.SoMau) mẫu hợp lệ."}
}
if($stats.CPU.SoMau -ge 3){
 if($Mode -eq 'Idle' -and $stats.CPU.TrungBinh -gt 15){Warn 'Cần kiểm tra' 'CPU idle' "Trung bình $($stats.CPU.TrungBinh)%" 'Xem top CPU; đo lại sau khi Windows Update/quét hoàn tất.'}
 elseif($stats.CPU.TrungBinh -ge 90){Warn 'Theo dõi' 'CPU tải cao' "Trung bình $($stats.CPU.TrungBinh)%" 'Đối chiếu tác vụ; tải cao có thể bình thường.'}
}
if($stats.RAMUsedPct.SoMau -ge 3 -and $stats.RAMUsedPct.TrungBinh -ge 85){Warn 'Cần kiểm tra' 'Áp lực RAM' "RAM trung bình $($stats.RAMUsedPct.TrungBinh)%" 'Đối chiếu RAM khả dụng, commit, paging; không dùng RAM cleaner.'}
if($stats.CommitPct.SoMau -ge 3 -and $stats.CommitPct.TrungBinh -ge 90){Warn 'Cần kiểm tra' 'Commit' "Commit trung bình $($stats.CommitPct.TrungBinh)%" 'Kiểm tra bộ nhớ ảo và ứng dụng; không tắt pagefile.'}
if($stats.MaxDiskBusyPct.SoMau -ge 3 -and $stats.MaxDiskBusyPct.TrungBinh -ge 90){Warn 'Theo dõi' 'Disk bận' "Ổ bận nhất trung bình $($stats.MaxDiskBusyPct.TrungBinh)%" 'Đối chiếu tác vụ, queue và tình trạng ổ.'}
if($stats.BusiestGPUEnginePct.SoMau -ge 3 -and $stats.BusiestGPUEnginePct.TrungBinh -ge 90){Warn 'Theo dõi' 'GPU tải cao' "Engine bận nhất trung bình $($stats.BusiestGPUEnginePct.TrungBinh)%" 'Đối chiếu FPS, frametime và tác vụ; có thể bình thường.'}
foreach($s in @($tempStart+$tempEnd)){if($null -ne $s.Celsius -and $s.Celsius -ge 90){Warn 'Cần kiểm tra' 'Nhiệt độ' "$($s.Sensor): $($s.Celsius)°C" 'Đối chiếu giới hạn model/cảm biến, tải, quạt và giảm xung; không dùng ngưỡng chung làm giới hạn an toàn.'}}
$rpt['HieuSuat']=[ordered]@{DurationRequested=$DurationSeconds;DurationActual=(Num $elapsed);IntervalRequested=$IntervalSeconds;SampleCount=$samples.Count;ThongKe=$stats;Mau=$samples.ToArray();TopCPU=@($processes|Where-Object {$null -ne $_.CPUAvgPct}|Sort-Object CPUAvgPct -Descending|Select-Object -First 15);TopRAM=@($processes|Sort-Object WorkingSetMiB -Descending|Select-Object -First 15);GhiChu='CPU tiến trình dùng delta CPU/số luồng, chỉ tiến trình tồn tại cả hai mốc. Working set có thể chia sẻ. GPU là engine bận nhất, không phải tổng GPU. Disk bận nhất có thể khác ổ giữa các mẫu. Truy vấn tuần tự làm lệch nhịp lấy mẫu.'}
$rpt['NhietDo']=[ordered]@{Before=$tempStart;After=$tempEnd;GhiChu='Không đo nhiệt độ đỉnh; không coi ACPI thermal zone là nhiệt CPU; không cài provider mới.'}
Step '8/8 - Tổng hợp và xuất báo cáo'
$rpt['CanhBao']=@($issues.ToArray()|Sort-Object @{Expression={switch($_.Muc){'Ưu tiên cao'{0};'Cần kiểm tra'{1};default{2}}}})
$rpt['DoBaoPhu']=$coverage.ToArray()
$rpt['KetLuan']=if($issues.Count){"Có $($issues.Count) dấu hiệu cần đối chiếu, chưa kết luận nguyên nhân."}else{'Không thấy dấu hiệu theo ngưỡng đã áp dụng; xem độ bao phủ, không khẳng định máy bình thường.'}
$rpt['HuongDanTheoMucDich']=switch($Purpose){
 'Gaming'{'Đo trong game thực tế; bổ sung FPS, frametime, VRAM, nhiệt đỉnh.'}
 'Office'{'Đo khi mở tài liệu, họp online và sử dụng trình duyệt.'}
 'Coding'{'Đo khi build, chạy IDE, Docker/WSL; xem commit và SSD.'}
 'Creative'{'Đo khi preview/render; bổ sung VRAM và thời gian render.'}
 'Streaming'{'Đo khi phát thử; xem encoding lag, rendering lag, dropped frames trong OBS.'}
 'LocalAI'{'Đo khi chạy model thực tế; bổ sung VRAM, tốc độ token và backend.'}
 'Battery'{'So sánh khi cắm sạc và dùng pin với cùng tác vụ.'}
 default{'Đo Idle và Normal riêng; nếu lag đo thêm Load trong tác vụ gây lỗi.'}
}
if(!$OutputDirectory){$OutputDirectory=[Environment]::GetFolderPath('DesktopDirectory');if(!$OutputDirectory -or !(Test-Path -LiteralPath $OutputDirectory -PathType Container)){$OutputDirectory=(Get-Location).Path}}
$dir=New-Item -ItemType Directory -Path $OutputDirectory -Force
$OutputDirectory=$dir.FullName
$base=Join-Path $OutputDirectory ('PC_Diagnostic_V2_'+(Get-Date -Format 'yyyyMMdd_HHmmss')+'_'+[guid]::NewGuid().ToString('N').Substring(0,6))
$txt=$base+'.txt';$json=$base+'.json'
$encoding=New-Object System.Text.UTF8Encoding($true)
[IO.File]::WriteAllText([IO.Path]::GetFullPath($json),(ConvertTo-Json -InputObject $rpt -Depth 15),$encoding)
# TXT chứa toàn bộ thông tin trừ từng mẫu chi tiết (đã có trong JSON).
$sb=New-Object System.Text.StringBuilder
[void]$sb.AppendLine('PC DIAGNOSTIC V2 | BÁO CÁO CHẨN ĐOÁN')
[void]$sb.AppendLine("Ngày: $($rpt.ThoiDiem) | Mục đích: $Purpose | Chế độ: $Mode | Admin: $admin")
[void]$sb.AppendLine($rpt.KetLuan)
[void]$sb.AppendLine("Số mẫu: $($samples.Count); Thời gian đo: $(Num $elapsed) giây.")
function Text-Value($value,[int]$depth=0){
 $indent='  '*$depth
 if($null -eq $value){[void]$sb.AppendLine($indent+'(không có dữ liệu)');return}
 if($value -is [string] -or $value -is [ValueType]){[void]$sb.AppendLine($indent+[string]$value);return}
 if($value -is [System.Collections.IDictionary]){
  foreach($k in $value.Keys){[void]$sb.AppendLine($indent+[string]$k+':');Text-Value $value[$k] ($depth+1)}
  return
 }
 if($value -is [System.Collections.IEnumerable]){
  $n=0;foreach($item in $value){$n++;[void]$sb.AppendLine($indent+'- Bản ghi '+$n);Text-Value $item ($depth+1)}
  if(!$n){[void]$sb.AppendLine($indent+'(không có bản ghi; xem độ bao phủ)')}
  return
 }
 foreach($prop in $value.PSObject.Properties){
  $v=$prop.Value
  if($null -eq $v){[void]$sb.AppendLine($indent+$prop.Name+': (không có dữ liệu)')}
  elseif($v -is [string] -or $v -is [ValueType]){[void]$sb.AppendLine($indent+$prop.Name+': '+[string]$v)}
  else{[void]$sb.AppendLine($indent+$prop.Name+':');Text-Value $v ($depth+1)}
 }
}
function Add-Text($title,$data){
 [void]$sb.AppendLine('')
 [void]$sb.AppendLine("===== $title =====")
 Text-Value $data
}
Add-Text 'CẢNH BÁO' $rpt.CanhBao
Add-Text 'THỐNG KÊ HIỆU SUẤT' $stats
Add-Text 'TOP CPU' $rpt.HieuSuat.TopCPU
Add-Text 'TOP RAM' $rpt.HieuSuat.TopRAM
foreach($key in @('CauHinh','LuuTru','HeThong','Mang','Pin','BaoMat','NhietDo','DoBaoPhu','HuongDanTheoMucDich')){Add-Text $key $rpt[$key]}
[void]$sb.AppendLine('Ngưỡng sàng lọc, không thay thế chẩn đoán. Xem lại tên ứng dụng/driver trước khi chia sẻ. JSON chứa dữ liệu mẫu đầy đủ.')
[IO.File]::WriteAllText([IO.Path]::GetFullPath($txt),$sb.ToString(),$encoding)
Write-Host ("Hoàn tất. "+$rpt.KetLuan) -ForegroundColor Green
Write-Host "TXT : $txt"
Write-Host "JSON: $json"
