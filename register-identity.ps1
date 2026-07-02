# ============================================================
#  register-identity.ps1
#  Registers the "Claude Code" identity for the notifications:
#  makes the toast show "Claude Code" + icon (not "Windows PowerShell").
#  Run ONCE (or whenever you change the icons).
#
#  Sources:
#    .\img\Claude code logo.jpg   -> large image (toast body)
#    .\icon\claudecode-color.png  -> small app icon (transparent)
# ============================================================
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$AppId = "ClaudeCode.Notifier"

# --- Copy assets from the repo to the installed folder ---
$dstIcons = Join-Path $HOME '.claude\scripts\icons'
New-Item -ItemType Directory -Force -Path $dstIcons | Out-Null

$logoSrc = Join-Path $PSScriptRoot 'img\Claude code logo.jpg'
$iconSrc = Join-Path $PSScriptRoot 'icon\claudecode-color.png'
$logoDst = Join-Path $dstIcons 'claude-code-logo.jpg'      # large image
$iconDst = Join-Path $dstIcons 'claude-code-appicon.png'   # app icon (transparent)
$icoDst  = Join-Path $dstIcons 'claude-code-appicon.ico'   # shortcut icon
Copy-Item -LiteralPath $logoSrc -Destination $logoDst -Force
Copy-Item -LiteralPath $iconSrc -Destination $iconDst -Force

# --- Generate the .ico (256x256, embedded PNG) from the transparent icon ---
$srcImg = [System.Drawing.Image]::FromFile($iconDst)
$bmp = New-Object System.Drawing.Bitmap(256,256)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.InterpolationMode = 'HighQualityBicubic'
$g.DrawImage($srcImg, 0, 0, 256, 256)
$g.Dispose(); $srcImg.Dispose()
$pngMs = New-Object System.IO.MemoryStream
$bmp.Save($pngMs, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
$pngBytes = $pngMs.ToArray(); $pngMs.Dispose()

$ms = New-Object System.IO.MemoryStream; $bw = New-Object System.IO.BinaryWriter($ms)
$bw.Write([UInt16]0); $bw.Write([UInt16]1); $bw.Write([UInt16]1)
$bw.Write([Byte]0); $bw.Write([Byte]0); $bw.Write([Byte]0); $bw.Write([Byte]0)
$bw.Write([UInt16]1); $bw.Write([UInt16]32)
$bw.Write([UInt32]$pngBytes.Length); $bw.Write([UInt32]22)
$bw.Write($pngBytes); $bw.Flush()
[System.IO.File]::WriteAllBytes($icoDst, $ms.ToArray())
$bw.Dispose(); $ms.Dispose()

# --- Clean up AUMIDs from previous iterations ---
foreach ($old in 'ClaudeCode.Agent','Anthropic.ClaudeCode') {
    Remove-Item "HKCU:\Software\Classes\AppUserModelId\$old" -Recurse -Force -ErrorAction SilentlyContinue
}

# --- Register the AppId (name + icon) ---
$reg = "HKCU:\Software\Classes\AppUserModelId\$AppId"
New-Item -Path $reg -Force | Out-Null
Set-ItemProperty $reg -Name DisplayName -Value "Claude Code" -Type String
Set-ItemProperty $reg -Name IconUri     -Value $iconDst      -Type String

# --- Interop: set System.AppUserModel.ID on the .lnk ---
if (-not ('Aumid.Link' -as [type])) {
Add-Type @'
using System;
using System.Runtime.InteropServices;
namespace Aumid {
    [ComImport, Guid("0000010b-0000-0000-C000-000000000046"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IPersistFile {
        void GetClassID(out Guid pClassID); [PreserveSig] int IsDirty();
        void Load([MarshalAs(UnmanagedType.LPWStr)] string n, int m);
        void Save([MarshalAs(UnmanagedType.LPWStr)] string n, [MarshalAs(UnmanagedType.Bool)] bool r);
        void SaveCompleted([MarshalAs(UnmanagedType.LPWStr)] string n);
        void GetCurFile([MarshalAs(UnmanagedType.LPWStr)] out string n);
    }
    [ComImport, Guid("886d8eeb-8cf2-4446-8d02-cdba1dbdcf99"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IPropertyStore {
        void GetCount(out uint c); void GetAt(uint i, out PROPERTYKEY k);
        void GetValue(ref PROPERTYKEY k, out PROPVARIANT v);
        void SetValue(ref PROPERTYKEY k, ref PROPVARIANT v); void Commit();
    }
    [StructLayout(LayoutKind.Sequential)]
    struct PROPERTYKEY { public Guid fmtid; public uint pid; public PROPERTYKEY(Guid f, uint p){ fmtid=f; pid=p; } }
    [StructLayout(LayoutKind.Sequential)]
    struct PROPVARIANT { public ushort vt; public ushort r1,r2,r3; public IntPtr p; public IntPtr p2; }
    public static class Link {
        [DllImport("ole32.dll")] static extern int PropVariantClear(ref PROPVARIANT pv);
        static readonly Guid CLSID_ShellLink = new Guid("00021401-0000-0000-C000-000000000046");
        public static void SetAumid(string lnk, string aumid) {
            object o = Activator.CreateInstance(Type.GetTypeFromCLSID(CLSID_ShellLink));
            ((IPersistFile)o).Load(lnk, 2);
            IPropertyStore ps = (IPropertyStore)o;
            PROPERTYKEY k = new PROPERTYKEY(new Guid("9F4C2855-9F79-4B39-A8D0-E1D42DE1D5F3"), 5);
            PROPVARIANT pv = new PROPVARIANT(); pv.vt = 31; pv.p = Marshal.StringToCoTaskMemUni(aumid);
            ps.SetValue(ref k, ref pv); ps.Commit(); PropVariantClear(ref pv);
            ((IPersistFile)o).Save(lnk, true); Marshal.ReleaseComObject(o);
        }
    }
}
'@
}

# --- Create the Start Menu shortcut with the AUMID ---
$lnk = Join-Path ([Environment]::GetFolderPath('Programs')) 'Claude Code.lnk'
$ws  = New-Object -ComObject WScript.Shell
$sc  = $ws.CreateShortcut($lnk)
$sc.TargetPath   = (Get-Command powershell.exe).Source
$sc.Description   = "Claude Code"
$sc.IconLocation = "$icoDst,0"
$sc.Save()
[Aumid.Link]::SetAumid($lnk, $AppId)

# --- Verify ---
$shell = New-Object -ComObject Shell.Application
$fi = $shell.Namespace((Split-Path $lnk)).ParseName((Split-Path $lnk -Leaf))
Write-Host ("AUMID on .lnk : " + $fi.ExtendedProperty("System.AppUserModel.ID"))
Write-Host ("DisplayName   : " + (Get-ItemProperty $reg).DisplayName)
Write-Host ("Assets        : logo=$([bool](Test-Path $logoDst)) icon=$([bool](Test-Path $iconDst)) ico=$([bool](Test-Path $icoDst))")
Write-Host "OK. Identity registered with AppId = $AppId"
