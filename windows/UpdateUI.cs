// 下雪蛙了 · 更新弹窗（自己画的深色小卡片，跟程序视觉一致，不用系统 MessageBox）
using System;
using System.Runtime.InteropServices;
using System.Threading;

static class UpdateUI
{
    // ---------- Win32 ----------
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    struct WNDCLASSEXW
    {
        public uint cbSize; public uint style; public IntPtr lpfnWndProc;
        public int cbClsExtra; public int cbWndExtra; public IntPtr hInstance;
        public IntPtr hIcon; public IntPtr hCursor; public IntPtr hbrBackground;
        public string lpszMenuName; public string lpszClassName; public IntPtr hIconSm;
    }
    [StructLayout(LayoutKind.Sequential)] struct POINT { public int x, y; }
    [StructLayout(LayoutKind.Sequential)] struct MSG { public IntPtr hwnd; public uint message; public IntPtr wParam, lParam; public uint time; public POINT pt; }
    [StructLayout(LayoutKind.Sequential)] struct RECT { public int Left, Top, Right, Bottom; }
    [StructLayout(LayoutKind.Sequential)] struct SIZE { public int cx, cy; }
    [StructLayout(LayoutKind.Sequential)] struct PAINTSTRUCT { public IntPtr hdc; public int fErase; public RECT rcPaint; public int fRestore, fIncUpdate; [MarshalAs(UnmanagedType.ByValArray, SizeConst = 32)] public byte[] rgbReserved; }
    [StructLayout(LayoutKind.Sequential)] struct TRACKMOUSEEVENT { public uint cbSize, dwFlags; public IntPtr hwndTrack; public uint dwHoverTime; }

    delegate IntPtr WndProcD(IntPtr h, uint m, IntPtr w, IntPtr l);

    [DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)] static extern ushort RegisterClassExW(ref WNDCLASSEXW wc);
    [DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)] static extern IntPtr CreateWindowExW(int exStyle, string cls, string title, int style, int x, int y, int w, int h, IntPtr parent, IntPtr menu, IntPtr inst, IntPtr param);
    [DllImport("user32.dll")] static extern IntPtr DefWindowProcW(IntPtr h, uint m, IntPtr w, IntPtr l);
    [DllImport("user32.dll")] static extern bool DestroyWindow(IntPtr h);
    [DllImport("user32.dll")] static extern void PostQuitMessage(int code);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetMessageW(out MSG msg, IntPtr h, uint min, uint max);
    [DllImport("user32.dll")] static extern bool TranslateMessage(ref MSG msg);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr DispatchMessageW(ref MSG msg);
    [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int cmd);
    [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] static extern bool InvalidateRect(IntPtr h, IntPtr rc, bool erase);
    [DllImport("user32.dll")] static extern bool GetClientRect(IntPtr h, out RECT rc);
    [DllImport("user32.dll")] static extern IntPtr BeginPaint(IntPtr h, out PAINTSTRUCT ps);
    [DllImport("user32.dll")] static extern bool EndPaint(IntPtr h, ref PAINTSTRUCT ps);
    [DllImport("user32.dll")] static extern int FillRect(IntPtr hdc, ref RECT rc, IntPtr brush);
    [DllImport("user32.dll")] static extern bool SetWindowRgn(IntPtr h, IntPtr rgn, bool redraw);
    [DllImport("user32.dll")] static extern int GetSystemMetrics(int i);
    [DllImport("user32.dll")] static extern IntPtr SetFocus(IntPtr h);
    [DllImport("user32.dll")] static extern bool TrackMouseEvent(ref TRACKMOUSEEVENT tme);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr LoadCursorW(IntPtr inst, IntPtr name);
    [DllImport("user32.dll")] static extern bool DrawIconEx(IntPtr hdc, int x, int y, IntPtr icon, int w, int h, uint step, IntPtr brush, uint flags);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr LoadIconW(IntPtr inst, IntPtr name);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern IntPtr GetModuleHandleW(string name);

    [DllImport("gdi32.dll")] static extern IntPtr CreateSolidBrush(int color);
    [DllImport("gdi32.dll")] static extern IntPtr CreatePen(int style, int width, int color);
    [DllImport("gdi32.dll")] static extern IntPtr SelectObject(IntPtr hdc, IntPtr obj);
    [DllImport("gdi32.dll")] static extern bool DeleteObject(IntPtr obj);
    [DllImport("gdi32.dll")] static extern bool RoundRect(IntPtr hdc, int l, int t, int r, int b, int w, int h);
    [DllImport("gdi32.dll")] static extern int SetBkMode(IntPtr hdc, int mode);
    [DllImport("gdi32.dll")] static extern int SetTextColor(IntPtr hdc, int color);
    [DllImport("gdi32.dll", CharSet = CharSet.Unicode)] static extern IntPtr CreateFontW(int h, int w, int esc, int ori, int weight, uint italic, uint underline, uint strike, uint charset, uint outPrec, uint clipPrec, uint quality, uint pitch, string face);
    [DllImport("gdi32.dll", CharSet = CharSet.Unicode)] static extern bool ExtTextOutW(IntPtr hdc, int x, int y, uint options, IntPtr lprect, string s, uint count, IntPtr dx);
    [DllImport("gdi32.dll", CharSet = CharSet.Unicode)] static extern bool GetTextExtentPoint32W(IntPtr hdc, string s, int count, out SIZE size);
    [DllImport("gdi32.dll")] static extern IntPtr CreateRoundRectRgn(int l, int t, int r, int b, int w, int h);

    const int WS_POPUP = unchecked((int)0x80000000);
    const int WS_EX_TOPMOST = 0x00000008;
    const int WS_EX_TOOLWINDOW = 0x00000080;
    const int WS_EX_APPWINDOW = 0x00040000;
    const int WM_CREATE = 0x0001, WM_DESTROY = 0x0002, WM_PAINT = 0x000F, WM_CLOSE = 0x0010;
    const int WM_MOUSEMOVE = 0x0200, WM_MOUSELEAVE = 0x02A3, WM_KEYDOWN = 0x0100, WM_LBUTTONUP = 0x0202;
    const int WM_ERASEBKGND = 0x0014;
    const uint TME_LEAVE = 0x00000002;
    const uint DT_LEFT = 0, DT_CENTER = 1, DT_VCENTER = 4, DT_WORDBREAK = 0x10, DT_SINGLELINE = 0x20, DT_NOPREFIX = 0x800;
    const int TRANSPARENT = 1, SW_SHOW = 5;

    const int W = 468, H = 306;
    static int rgb(byte r, byte g, byte b) { return r | (g << 8) | (b << 16); }

    static WndProcD proc;
    static IntPtr hwnd, icon;
    static int result;
    static bool hoverPrimary, hoverSecondary, hoverClose;
    static RECT btnPrimary, btnSecondary, btnClose;
    static string ver = "", cur = "", notes = "";
    static bool forceMode;

    /// 弹窗请求（Net 在后台线程填好，主线程收到 WM_UPDATE 后弹）
    public sealed class Ask
    {
        public string ver = "", cur = "", notes = "";
        public bool force;
        public int result;
        public System.Threading.ManualResetEventSlim done;
    }

    /// 必须在程序自己的界面线程上调用（会跑一个模态消息循环，直到用户点了按钮）
    /// 返回 1 = 去下载，0 = 稍后
    public static int ShowModal(string newVersion, string currentVersion, string noteText, bool force)
    {
        ver = newVersion ?? ""; cur = currentVersion ?? ""; notes = noteText ?? ""; forceMode = force;
        hoverPrimary = hoverSecondary = hoverClose = false;
        btnPrimary = btnSecondary = btnClose = new RECT();
        int r = 0;
        for (int i = 0; i < 3; i++)              // 极少数情况下建窗会失败，重试几次
        {
            try
            {
                r = RunCore();
                if (hwnd != IntPtr.Zero) break;
            }
            catch (Exception ex)
            {
                try { System.IO.File.AppendAllText(System.IO.Path.Combine(System.IO.Path.GetTempPath(), "xiaxuewale-net.log"), "UpdateUI 出错了: " + ex + "\r\n"); } catch { }
            }
            System.Threading.Thread.Sleep(150);
        }
        return r;
    }


    static int RunCore()
    {
        result = 0;
        IntPtr inst = GetModuleHandleW(null);
        if (proc == null) proc = WndProc;
        var wc = new WNDCLASSEXW
        {
            cbSize = (uint)Marshal.SizeOf<WNDCLASSEXW>(),
            lpfnWndProc = Marshal.GetFunctionPointerForDelegate(proc),
            hInstance = inst,
            hCursor = LoadCursorW(IntPtr.Zero, (IntPtr)32512),
            lpszClassName = "XiaXueWaLeUpdateWnd",
        };

        RegisterClassExW(ref wc);
        int sw = GetSystemMetrics(0), sh = GetSystemMetrics(1);
        int x = (sw - W) / 2, y = (sh - H) / 2 - 40;

        hwnd = CreateWindowExW(WS_EX_TOPMOST | WS_EX_TOOLWINDOW, "XiaXueWaLeUpdateWnd", "下雪蛙了 · 有新版本",
                               WS_POPUP, x, y, W, H, IntPtr.Zero, IntPtr.Zero, inst, IntPtr.Zero);
        if (hwnd == IntPtr.Zero) return 0;   // 建窗失败，外层会再试一次

        IntPtr rgn = CreateRoundRectRgn(0, 0, W + 1, H + 1, 22, 22);
        SetWindowRgn(hwnd, rgn, false);

        icon = LoadIconW(inst, (IntPtr)32512);   // 就是 exe 里内嵌的那朵金色雪花
        ShowWindow(hwnd, SW_SHOW);
        SetForegroundWindow(hwnd);
        SetFocus(hwnd);

        MSG msg;
        while (GetMessageW(out msg, IntPtr.Zero, 0, 0) > 0)
        {
            TranslateMessage(ref msg);
            DispatchMessageW(ref msg);
        }
        return result;
    }

    static IntPtr WndProc(IntPtr h, uint m, IntPtr w, IntPtr l)
    {
        switch (m)
        {
            case WM_PAINT:
                {
                    PAINTSTRUCT ps;
                    IntPtr hdc = BeginPaint(h, out ps);
                    Paint(hdc);
                    EndPaint(h, ref ps);
                    return IntPtr.Zero;
                }
            case WM_ERASEBKGND:
                return (IntPtr)1;                 // 全部自己画，不要闪烁

            case WM_MOUSEMOVE:
                {
                    int mx = (short)((long)l & 0xFFFF), my = (short)(((long)l >> 16) & 0xFFFF);
                    bool p = In(mx, my, btnPrimary), s = In(mx, my, btnSecondary);
                    if (p != hoverPrimary || s != hoverSecondary)
                    {
                        hoverPrimary = p; hoverSecondary = s;
                        InvalidateRect(h, IntPtr.Zero, false);
                    }
                    var tme = new TRACKMOUSEEVENT { cbSize = (uint)Marshal.SizeOf<TRACKMOUSEEVENT>(), dwFlags = TME_LEAVE, hwndTrack = h };
                    TrackMouseEvent(ref tme);
                    return IntPtr.Zero;
                }
            case WM_MOUSELEAVE:
                if (hoverPrimary || hoverSecondary)
                {
                    hoverPrimary = hoverSecondary = false;
                    InvalidateRect(h, IntPtr.Zero, false);
                }
                return IntPtr.Zero;

            case WM_LBUTTONUP:
                {
                    int mx = (short)((long)l & 0xFFFF), my = (short)(((long)l >> 16) & 0xFFFF);
                    if (!forceMode && In(mx, my, btnClose)) { result = 0; DestroyWindow(h); }
                    else if (In(mx, my, btnPrimary)) { result = 1; DestroyWindow(h); }
                    else if (In(mx, my, btnSecondary)) { result = 0; DestroyWindow(h); }
                    return IntPtr.Zero;
                }
            case WM_KEYDOWN:
                if ((long)w == 27) { result = 0; DestroyWindow(h); }        // Esc
                else if ((long)w == 13) { result = 1; DestroyWindow(h); }   // Enter
                return IntPtr.Zero;

            case WM_CLOSE:
                result = 0;
                DestroyWindow(h);
                return IntPtr.Zero;

            case WM_DESTROY:
                PostQuitMessage(0);
                return IntPtr.Zero;
        }
        return DefWindowProcW(h, m, w, l);
    }

    static bool In(int x, int y, RECT r) => x >= r.Left && x <= r.Right && y >= r.Top && y <= r.Bottom;

    static int Measure(IntPtr hdc, string s)
    {
        if (string.IsNullOrEmpty(s)) return 0;
        SIZE sz;
        if (!GetTextExtentPoint32W(hdc, s, s.Length, out sz)) return 0;
        return sz.cx;
    }

    static void DrawLine(IntPtr hdc, string s, int x, int y, int w, bool centered)
    {
        if (string.IsNullOrEmpty(s)) return;
        int sx = centered ? x + (w - Measure(hdc, s)) / 2 : x;
        ExtTextOutW(hdc, sx, y, 0, IntPtr.Zero, s, (uint)s.Length, IntPtr.Zero);
    }

    // 自己折行 + ExtTextOut 出字（不依赖 DrawText）
    static void Text(IntPtr hdc, string s, int x, int y, int w, int h, int size, bool bold, int color, uint flags)
    {
        if (string.IsNullOrEmpty(s)) return;
        bool centered = (flags & DT_CENTER) != 0;
        bool wrap = (flags & DT_WORDBREAK) != 0;

        IntPtr f = CreateFontW(-size, 0, 0, 0, bold ? 700 : 400, 0, 0, 0, 1, 0, 0, 5, 0, "Microsoft YaHei UI");
        IntPtr old = SelectObject(hdc, f);
        SetTextColor(hdc, color);
        SetBkMode(hdc, TRANSPARENT);

        int lineH = (int)(size * 1.6), cy = y, bottom = y + h;
        foreach (var raw in s.Replace("\r", "").Split('\n'))
        {
            if (!wrap)
            {
                DrawLine(hdc, raw, x, cy, w, centered);
                cy += lineH;
                if (cy > bottom) break;
                continue;
            }
            string curLine = "";
            foreach (var ch in raw)
            {
                string test = curLine + ch;
                if (curLine.Length > 0 && Measure(hdc, test) > w)
                {
                    DrawLine(hdc, curLine, x, cy, w, centered);
                    cy += lineH;
                    curLine = ch.ToString();
                    if (cy > bottom) break;
                }
                else curLine = test;
            }
            if (curLine.Length > 0)
            {
                DrawLine(hdc, curLine, x, cy, w, centered);
                cy += lineH;
            }
            if (cy - lineH > bottom) break;
        }

        SelectObject(hdc, old);
        DeleteObject(f);
    }

    static void Paint(IntPtr hdc)
    {
        int w = W, h = H;

        // 背景：深青黑 + 顶部一点点亮
        IntPtr bg = CreateSolidBrush(rgb(9, 24, 29));
        var all = new RECT { Left = 0, Top = 0, Right = w, Bottom = h };
        FillRect(hdc, ref all, bg);
        IntPtr bgTop = CreateSolidBrush(rgb(14, 34, 41));
        var top = new RECT { Left = 0, Top = 0, Right = w, Bottom = 96 };
        FillRect(hdc, ref top, bgTop);

        // 描边
        IntPtr pen = CreatePen(0, 1, rgb(34, 78, 88));
        IntPtr old = SelectObject(hdc, pen);
        IntPtr nullBrush = CreateSolidBrush(rgb(9, 24, 29));
        IntPtr oldBrush = SelectObject(hdc, nullBrush);
        RoundRect(hdc, 0, 0, w, h, 22, 22);
        SelectObject(hdc, oldBrush);
        SelectObject(hdc, old);
        DeleteObject(nullBrush);
        DeleteObject(pen);

        // 图标
        if (icon != IntPtr.Zero) DrawIconEx(hdc, 26, 26, icon, 52, 52, 0, IntPtr.Zero, 3);

        // 标题 / 副标题
        Text(hdc, forceMode ? "必须更新啦" : "有新版本啦", 94, 28, w - 120, 26, 20, true, rgb(240, 250, 252), DT_LEFT | DT_SINGLELINE);
        Text(hdc, (string.IsNullOrEmpty(cur) ? "新版本 v" + ver : "新版本 v" + ver + "　·　当前 v" + cur), 94, 58, w - 150, 20, 13, false, rgb(120, 170, 180), DT_LEFT | DT_SINGLELINE);

        // 右上角关闭（强制更新时不给关）
        if (!forceMode)
        {
            btnClose = new RECT { Left = w - 52, Top = 14, Right = w - 14, Bottom = 52 };
            if (hoverClose) Text(hdc, "✕", btnClose.Left, btnClose.Top + 11, 38, 20, 15, false, rgb(226, 244, 248), DT_CENTER | DT_SINGLELINE);
            else Text(hdc, "✕", btnClose.Left, btnClose.Top + 11, 38, 20, 15, false, rgb(84, 126, 136), DT_CENTER | DT_SINGLELINE);
        }

        // 说明
        if (!string.IsNullOrWhiteSpace(notes))
            Text(hdc, notes.Trim(), 28, 96, w - 56, 96, 13, false, rgb(168, 202, 208), DT_LEFT | DT_WORDBREAK);
        else
            Text(hdc, "这次更新带来了新的奶蛙和小雪花，装上试试？", 28, 96, w - 56, 96, 13, false, rgb(168, 202, 208), DT_LEFT | DT_WORDBREAK);

        // 底部小字提示
        Text(hdc, "下载后直接覆盖旧文件，雪量、位置这些设置都会保留", 28, h - 104, w - 56, 18, 11, false, rgb(96, 138, 148), DT_LEFT | DT_SINGLELINE);

        // 分隔线
        IntPtr linePen = CreatePen(0, 1, rgb(26, 56, 64));
        SelectObject(hdc, linePen);
        var lr = new RECT { Left = 28, Top = h - 74, Right = w - 28, Bottom = h - 73 };
        FillRect(hdc, ref lr, CreateSolidBrush(rgb(26, 56, 64)));
        SelectObject(hdc, old);
        DeleteObject(linePen);

        // 按钮
        int bh = 36, by = h - 58;
        int bw = 104;
        btnSecondary = new RECT { Left = w - 28 - bw - 12 - bw, Top = by, Right = w - 28 - bw - 12, Bottom = by + bh };
        btnPrimary = new RECT { Left = w - 28 - bw, Top = by, Right = w - 28, Bottom = by + bh };
        if (forceMode) btnSecondary = new RECT();

        if (!forceMode)
        {
            int sbg = hoverSecondary ? rgb(16, 42, 49) : rgb(12, 30, 36);
            IntPtr b1 = CreateSolidBrush(sbg);
            IntPtr p1 = CreatePen(0, 1, rgb(40, 88, 98));
            old = SelectObject(hdc, b1); IntPtr ob = SelectObject(hdc, p1);
            RoundRect(hdc, btnSecondary.Left, btnSecondary.Top, btnSecondary.Right, btnSecondary.Bottom, 10, 10);
            SelectObject(hdc, ob); SelectObject(hdc, old);
            DeleteObject(b1); DeleteObject(p1);
            Text(hdc, "先 不 更", btnSecondary.Left, btnSecondary.Top + 8, bw, 20, 13, false, rgb(150, 186, 192), DT_CENTER | DT_SINGLELINE);
        }

        int pbg = hoverPrimary ? rgb(255, 226, 140) : rgb(255, 206, 84);
        IntPtr b2 = CreateSolidBrush(pbg);
        old = SelectObject(hdc, b2);
        RoundRect(hdc, btnPrimary.Left, btnPrimary.Top, btnPrimary.Right, btnPrimary.Bottom, 10, 10);
        SelectObject(hdc, old);
        DeleteObject(b2);
        Text(hdc, forceMode ? "去 下 载" : "去 下 载", btnPrimary.Left, btnPrimary.Top + 8, bw, 20, 13, true, rgb(16, 32, 38), DT_CENTER | DT_SINGLELINE);

        DeleteObject(bg); DeleteObject(bgTop);
    }
}
