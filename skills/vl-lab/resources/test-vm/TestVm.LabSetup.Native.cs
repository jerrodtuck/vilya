using System;
using System.ComponentModel;
using System.Runtime.InteropServices;

// Only for the explicit administrator setup entry. Never adds token privileges.
public sealed class VilyaLabRestorePrivilege : IDisposable {
    [StructLayout(LayoutKind.Sequential)] struct Luid { public UInt32 Low; public Int32 High; }
    [StructLayout(LayoutKind.Sequential)] struct Privilege { public UInt32 Count; public Luid Id; public UInt32 Attributes; }
    [DllImport("advapi32.dll", SetLastError=true)] static extern bool OpenProcessToken(IntPtr process, UInt32 access, out IntPtr token);
    [DllImport("advapi32.dll", CharSet=CharSet.Unicode, SetLastError=true)] static extern bool LookupPrivilegeValue(string system, string name, out Luid id);
    [DllImport("advapi32.dll", SetLastError=true)] static extern bool AdjustTokenPrivileges(IntPtr token, bool disableAll, ref Privilege state, UInt32 length, out Privilege previous, out UInt32 returned);
    [DllImport("advapi32.dll", SetLastError=true)] static extern bool GetTokenInformation(IntPtr token, int type, IntPtr buffer, UInt32 length, out UInt32 returned);
    [DllImport("kernel32.dll")] static extern IntPtr GetCurrentProcess();
    [DllImport("kernel32.dll", SetLastError=true)] static extern bool CloseHandle(IntPtr handle);
    IntPtr token;
    Privilege previous;
    bool changed;
    public static bool HasRestorePrivilege() {
        IntPtr token;
        if (!OpenProcessToken(GetCurrentProcess(), 8, out token)) throw new Win32Exception(Marshal.GetLastWin32Error());
        IntPtr buffer=IntPtr.Zero;
        try {
            Luid id;
            if (!LookupPrivilegeValue(null,"SeRestorePrivilege",out id)) throw new Win32Exception(Marshal.GetLastWin32Error());
            UInt32 needed;
            GetTokenInformation(token,3,IntPtr.Zero,0,out needed);
            if (needed<4) throw new InvalidOperationException("Token privilege query failed.");
            buffer=Marshal.AllocHGlobal(checked((int)needed));
            if (!GetTokenInformation(token,3,buffer,needed,out needed)) throw new Win32Exception(Marshal.GetLastWin32Error());
            int count=Marshal.ReadInt32(buffer);
            if (count<0 || count>(needed-4)/12) throw new InvalidOperationException("Invalid token privilege layout.");
            for(int i=0;i<count;i++) {
                int offset=4+i*12;
                if(unchecked((UInt32)Marshal.ReadInt32(buffer,offset))==id.Low && Marshal.ReadInt32(buffer,offset+4)==id.High) return true;
            }
            return false;
        } finally { if(buffer!=IntPtr.Zero) Marshal.FreeHGlobal(buffer); CloseHandle(token); }
    }
    public static VilyaLabRestorePrivilege EnableExisting() {
        var scope=new VilyaLabRestorePrivilege();
        try {
            if (!OpenProcessToken(GetCurrentProcess(),40,out scope.token)) throw new Win32Exception(Marshal.GetLastWin32Error());
            Luid id;
            if (!LookupPrivilegeValue(null,"SeRestorePrivilege",out id)) throw new Win32Exception(Marshal.GetLastWin32Error());
            var wanted=new Privilege { Count=1,Id=id,Attributes=2 };
            UInt32 returned;
            bool ok=AdjustTokenPrivileges(scope.token,false,ref wanted,(UInt32)Marshal.SizeOf(typeof(Privilege)),out scope.previous,out returned);
            int error=Marshal.GetLastWin32Error();
            scope.changed=scope.previous.Count!=0;
            if(!ok || error!=0) throw new Win32Exception(error,"Existing SeRestorePrivilege could not be enabled; no privilege was granted.");
            return scope;
        } catch { scope.Dispose(); throw; }
    }
    public void Dispose() {
        if(token==IntPtr.Zero) return;
        try {
            if(changed) {
                Privilege discarded; UInt32 returned;
                if(!AdjustTokenPrivileges(token,false,ref previous,(UInt32)Marshal.SizeOf(typeof(Privilege)),out discarded,out returned) || Marshal.GetLastWin32Error()!=0)
                    throw new InvalidOperationException("Failed to restore the setup process privilege state; close this setup process.");
            }
        } finally { CloseHandle(token); token=IntPtr.Zero; }
    }
}
