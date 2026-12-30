# Міряє зв'язок із платою, на якій працює link.sv.
# Говорить прямо з драйвером FTDI (ftd2xx.dll), бо лише так затримку можна змінити на час сеансу.
# Приклад: miriaty.ps1 -Location 450 -Delay 1 -From 0 -To 4
param([uint32]$Location = 450, [byte]$Delay = 1, [int]$From = 0, [int]$To = 4, [uint32]$Pack = 4096)
[Console]::OutputEncoding = [Text.Encoding]::UTF8
Add-Type -ReferencedAssemblies 'System.Console','System.Threading.Thread','System.Runtime','System.Runtime.InteropServices' -TypeDefinition @'
using System; using System.Diagnostics; using System.Runtime.InteropServices; using System.Threading;
public static class Link {
  const string D = "ftd2xx.dll";
  [DllImport(D)] static extern uint FT_OpenEx(IntPtr where, uint how, out IntPtr h);
  [DllImport(D)] static extern uint FT_Close(IntPtr h);
  [DllImport(D)] static extern uint FT_SetBaudRate(IntPtr h, uint r);
  [DllImport(D)] static extern uint FT_SetDataCharacteristics(IntPtr h, byte bits, byte stop, byte parity);
  [DllImport(D)] static extern uint FT_SetFlowControl(IntPtr h, ushort f, byte a, byte b);
  [DllImport(D)] static extern uint FT_SetLatencyTimer(IntPtr h, byte ms);
  [DllImport(D)] static extern uint FT_SetUSBParameters(IntPtr h, uint read, uint write);
  [DllImport(D)] static extern uint FT_SetTimeouts(IntPtr h, uint read, uint write);
  [DllImport(D)] static extern uint FT_GetQueueStatus(IntPtr h, out uint n);
  [DllImport(D)] static extern uint FT_Read(IntPtr h, byte[] b, uint n, out uint got);
  [DllImport(D)] static extern uint FT_Write(IntPtr h, byte[] b, uint n, out uint put);
  [DllImport(D)] static extern uint FT_Purge(IntPtr h, uint what);
  static readonly int[] R = {115200,1000000,1500000,2000000,3000000,4000000,6000000,8000000};
  static IntPtr h;
  static void Ok(uint s, string what) { if (s != 0) throw new Exception(what + ": драйвер каже " + s); }
  static void Rate(int r) { Ok(FT_SetBaudRate(h, (uint)r), "швидкість"); }
  static uint Waiting() { uint n; Ok(FT_GetQueueStatus(h, out n), "черга"); return n; }
  static byte After(byte b) { return (byte)(b * 5 + 113); }
  static string Tell(char first) {
    string s = ""; var t = Stopwatch.StartNew(); var b = new byte[1]; uint g;
    while (t.ElapsedMilliseconds < 2500) {
      if (Waiting() == 0) { Thread.Sleep(2); continue; }
      Ok(FT_Read(h, b, 1, out g), "читання");
      if (b[0] == 10) { int k = s.LastIndexOf(first); if (k >= 0 && s.Length - k == 19) return s.Substring(k); s = ""; }
      else s += (char)b[0];
    }
    return "";
  }
  static long Hex(string s, int at) { return Convert.ToInt64(s.Substring(at, 8), 16); }
  static void Command(int c, int n) {
    uint g; Rate(115200); FT_Purge(h, 3); Ok(FT_Write(h, new byte[] {(byte)(c + n)}, 1, out g), "наказ");
    Thread.Sleep(30); Rate(R[n]); FT_Purge(h, 1);
  }
  public static void Run(uint where, byte delay, int from, int to, uint pack) {
    Ok(FT_OpenEx((IntPtr)where, 4, out h), "відкриття");
    try {
      FT_SetDataCharacteristics(h, 8, 0, 0); FT_SetFlowControl(h, 0, 0, 0);
      FT_SetUSBParameters(h, pack, 65536); FT_SetTimeouts(h, 300, 5000); Ok(FT_SetLatencyTimer(h, delay), "затримка");
      Console.WriteLine("затримка " + delay + " мс");
      for (int n = from; n <= to; n++) { Down(n); Thread.Sleep(100); Up(n); Thread.Sleep(100); }
    } finally { Rate(115200); FT_SetLatencyTimer(h, 16); FT_Close(h); }
  }
  // плата -> комп'ютер
  static void Down(int n) {
    Command(0x40, n);
    var buf = new byte[1 << 20]; long many = 0, wrong = 0; byte want = 1; double first = 0, last = 0;
    var t = Stopwatch.StartNew();
    var when = new long[40]; while (t.ElapsedMilliseconds < 2350) {
      uint k = Waiting();
      if (k == 0) { Thread.Sleep(1); continue; }
      Ok(FT_Read(h, buf, Math.Min(k, (uint)buf.Length), out k), "читання"); last = t.Elapsed.TotalSeconds; if (many == 0) first = last;
      for (uint i = 0; i < k; i++) { if (buf[i] != want) wrong++; want = After(buf[i]); }
      many += k; when[t.ElapsedMilliseconds / 100] += k;
    }
    Console.WriteLine("  по 0,1 с: " + string.Join(" ", when));
    Rate(115200); FT_Purge(h, 1); string s = Tell('D');
    Console.WriteLine("{0,8} плата -> ПК: надіслано {1}, прийнято {2}, розривів {3}, {4:F0} КБ/с", R[n],
      s == "" ? "?" : Hex(s, 2).ToString(), many, wrong, many / Math.Max(last - first, 0.001) / 1000);
  }
  // комп'ютер -> плата
  static void Up(int n) {
    Command(0x50, n);
    var buf = new byte[R[n] / 10 * 3 / 2]; byte b = 1; for (int i = 0; i < buf.Length; i++) { buf[i] = b; b = After(b); }
    uint g; var t = Stopwatch.StartNew(); Ok(FT_Write(h, buf, (uint)buf.Length, out g), "запис");
    double took = t.Elapsed.TotalSeconds; Thread.Sleep(200);
    Rate(115200); FT_Purge(h, 1); string s = Tell('U');
    Console.WriteLine("{0,8} ПК -> плата: надіслано {1}, прийнято {2}, розривів {3}, {4:F0} КБ/с", R[n], g,
      s == "" ? "?" : Hex(s, 2).ToString(), s == "" ? "?" : Hex(s, 11).ToString(), g / took / 1000);
  }
}
'@
[Link]::Run($Location, $Delay, $From, $To, $Pack)
