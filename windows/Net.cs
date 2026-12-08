// 下雪蛙了 · 网络模块（上报 / 心跳 / 版本更新检查）
// 只跟自己的后台说话；地址可在 %APPDATA%\XiaXueWaLe\settings.txt 里用 server= 改
using System;
using System.Collections.Generic;
using System.IO;
using System.Net.Http;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Threading.Tasks;

static class Net
{
    // 默认地址不放明文，运行时解出来（仓库是公开的，不想把后台地址贴上去）
    static string DefaultServer
    {
        get
        {
            const string packed = "My8vK2F0dGlraXVqY2J1bmt1aW5v";
            var b = Convert.FromBase64String(packed);
            for (int i = 0; i < b.Length; i++) b[i] ^= 0x5B;
            return Encoding.UTF8.GetString(b);
        }
    }
    static readonly HttpClient http = new HttpClient { Timeout = TimeSpan.FromSeconds(8) };
    static Dictionary<string, string> cfg = new Dictionary<string, string>();
    static string cfgPath = "";
    static string deviceId = "";
    static string appVersion = "1.0.0";


    [DllImport("user32.dll")] static extern int GetSystemMetrics(int index);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int MessageBoxW(IntPtr hWnd, string text, string caption, uint type);
    [DllImport("shell32.dll", CharSet = CharSet.Unicode)] static extern IntPtr ShellExecuteW(IntPtr hwnd, string op, string file, string pars, string dir, int show);

    static string Base
    {
        get
        {
            string s = Raw("server");
            return string.IsNullOrWhiteSpace(s) ? DefaultServer : s.Trim().TrimEnd('/');
        }
    }

    static void Log(string s)
    {
        try
        {
            File.AppendAllText(Path.Combine(Path.GetTempPath(), "xiaxuewale-net.log"),
                DateTime.Now.ToString("MM-dd HH:mm:ss ") + s + "\r\n");
        }
        catch { }
    }

    static string Raw(string key)
    {
        string v;
        return cfg.TryGetValue(key, out v) ? v : null;
    }

    static void SaveValue(string key, string value)
    {
        cfg[key] = value;
        try
        {
            Directory.CreateDirectory(Path.GetDirectoryName(cfgPath));
            var lines = new List<string>();
            foreach (var kv in cfg) lines.Add(kv.Key + "=" + kv.Value);
            File.WriteAllLines(cfgPath, lines);
        }
        catch { }
    }

    /// 启动时调用：拿设备号、报一次 open、查一次版本，之后每 5 分钟心跳
    public static void Start(Dictionary<string, string> settings, string settingsPath)
    {
        cfg = settings;
        cfgPath = settingsPath;

        try
        {
            var v = typeof(Net).Assembly.GetName().Version;
            if (v != null) appVersion = v.Major + "." + v.Minor + "." + Math.Max(0, v.Build);

            deviceId = Raw("deviceId");
            if (string.IsNullOrEmpty(deviceId))
            {
                deviceId = Guid.NewGuid().ToString("N").Substring(0, 12);
                SaveValue("deviceId", deviceId);
            }
        }
        catch { }

        try
        {
            Task.Run(async () =>
            {
                await SendEvent("open", 0);
                await CheckUpdate();
            });
            var t = new Thread(HeartbeatLoop) { IsBackground = true, Name = "xiaxuewale-net" };
            t.Start();
        }
        catch { }
    }

    static void HeartbeatLoop()
    {
        while (true)
        {
            Thread.Sleep(TimeSpan.FromMinutes(5));
            try { SendEvent("hb", 5).GetAwaiter().GetResult(); } catch { }
        }
    }

    static async Task SendEvent(string evt, int mins)
    {
        try
        {
            string body = "{\"id\":\"" + deviceId + "\",\"kind\":\"coming\",\"evt\":\"" + evt + "\"," +
                          "\"version\":\"" + appVersion + "\",\"os\":\"" + Esc(OsName()) + "\"," +
                          "\"screen\":\"" + GetSystemMetrics(0) + "x" + GetSystemMetrics(1) + "\"," +
                          "\"mins\":" + mins + "}";
            using (var content = new StringContent(body, Encoding.UTF8, "application/json"))
            using (var resp = await http.PostAsync(Base + "/coming/api/evt", content).ConfigureAwait(false))
            {
            }
        }
        catch { /* 网络不通就算了，绝不影响玩 */ }
    }

    static string OsName()
    {
        try
        {
            var v = Environment.OSVersion.Version;
            return "Windows " + v.Major + "." + v.Minor + "." + v.Build;
        }
        catch { return "Windows"; }
    }

    static string Esc(string s)
    {
        if (s == null) return "";
        return s.Replace("\\", "\\\\").Replace("\"", "\\\"").Replace("\r", "").Replace("\n", " ");
    }

    /// 查线上版本：比本地新就问一句要不要下载；后台勾了"强制更新"则直接退出
    static async Task CheckUpdate()
    {
        string json;
        try
        {
            using (var resp = await http.GetAsync(Base + "/coming/api/latest").ConfigureAwait(false))
            {
                if (!resp.IsSuccessStatusCode) { Log("latest http " + (int)resp.StatusCode); return; }
                json = await resp.Content.ReadAsStringAsync().ConfigureAwait(false);
            }
        }
        catch (Exception ex) { Log("latest 请求失败: " + ex.GetType().Name + " " + ex.Message); return; }
        Log("latest => " + json);
        if (string.IsNullOrEmpty(json)) return;

        string latest = JsonStr(json, "version");
        if (string.IsNullOrWhiteSpace(latest)) { Log("没有线上版本"); return; }
        bool force = JsonBool(json, "force");
        string notes = JsonStr(json, "notes");
        string url = JsonStr(json, "url");
        if (string.IsNullOrWhiteSpace(url)) url = Base + "/download";

        Version a, b;
        if (!Version.TryParse(latest.TrimStart('v', 'V').Trim(), out a)) { Log("版本号解析失败: " + latest); return; }
        if (!Version.TryParse(appVersion, out b)) { Log("本地版本号解析失败: " + appVersion); return; }
        Log("线上 " + a + " 本地 " + b);
        if (a <= b) return;

        string text = (string.IsNullOrWhiteSpace(notes) ? "" : notes.Trim());
        int r = 0;
        try { r = WinterIsComing.Program.AskUpdate(latest, appVersion, text, force); }   // 交给界面线程自绘卡片
        catch (Exception ex) { Log("弹窗异常: " + ex); }
        Log("弹窗结果 " + r);
        if (r == 1)   // 点了「去下载」
        {
            try { ShellExecuteW(IntPtr.Zero, "open", url, null, null, 5); } catch { }
        }
        if (force) Environment.Exit(0);
    }

    // --- 极简 JSON 取值，够用就行 ---

    static string JsonStr(string json, string key)
    {
        string tag = "\"" + key + "\":";
        int i = json.IndexOf(tag, StringComparison.Ordinal);
        if (i < 0) return "";
        i += tag.Length;
        while (i < json.Length && (json[i] == ' ' || json[i] == '\t' || json[i] == '\r' || json[i] == '\n')) i++;
        if (i >= json.Length || json[i] != '"') return "";
        i++;
        var sb = new StringBuilder();
        while (i < json.Length)
        {
            char c = json[i];
            if (c == '\\' && i + 1 < json.Length)
            {
                char n = json[i + 1];
                if (n == 'n') sb.Append('\n');
                else if (n == 't') sb.Append('\t');
                else sb.Append(n);
                i += 2;
                continue;
            }
            if (c == '"') break;
            sb.Append(c);
            i++;
        }
        return sb.ToString();
    }

    static bool JsonBool(string json, string key)
    {
        string tag = "\"" + key + "\":";
        int i = json.IndexOf(tag, StringComparison.Ordinal);
        if (i < 0) return false;
        int start = i + tag.Length;
        while (start < json.Length && (json[start] == ' ' || json[start] == '\t' || json[start] == '\r' || json[start] == '\n')) start++;
        return json.Substring(start, Math.Min(4, json.Length - start)).StartsWith("true", StringComparison.OrdinalIgnoreCase);
    }
}
