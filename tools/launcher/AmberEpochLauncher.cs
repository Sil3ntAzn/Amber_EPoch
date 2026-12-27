using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.IO;
using System.IO.Compression;
using System.Net;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Web.Script.Serialization;
using System.Windows.Forms;

namespace AmberEpochLauncher
{
    public class UpdaterConfig
    {
        public string source_mode = "auto";           // "auto" | "github" | "folder" | "url"
        public string github_repo = "Sil3ntAzn/Amber_EPoch";
        public string github_token = "";              // Optional PAT for private repos
        public string update_folder = "";             // Optional local / OneDrive / Google Drive / USB / UNC folder
        public string manifest_url = "";              // Optional direct manifest.json or .zip/.exe URL
        public bool auto_check_on_launch = true;
        public bool auto_download_and_install = true;
        public bool auto_launch_after_update = false;
    }

    public class UpdateInfo
    {
        public bool UpdateAvailable;
        public string SourceKind;       // "github" | "folder" | "url"
        public string SourceLabel;
        public string RemoteVersion;
        public string LocalVersion;
        public string Notes;
        public string DownloadUrl;      // For github/url
        public bool UseGitHubAssetAuth; // True when downloading via GitHub API asset endpoint with Bearer token
        public string LocalFilePath;    // For folder source
        public string FileName;
        public string ExpectedSha256;
        public string ExpectedExeSha256;
        public long FileSize;
        public string ErrorMessage;
    }

    public static class Theme
    {
        public static readonly Color BgDeep      = Color.FromArgb(20, 21, 26);
        public static readonly Color BgCard      = Color.FromArgb(29, 31, 39);
        public static readonly Color BgInput     = Color.FromArgb(16, 17, 22);
        public static readonly Color Bronze      = Color.FromArgb(140, 98, 57);
        public static readonly Color BronzeLight = Color.FromArgb(186, 138, 82);
        public static readonly Color Amber       = Color.FromArgb(244, 162, 54);
        public static readonly Color AmberHover  = Color.FromArgb(255, 190, 92);
        public static readonly Color AmberBright = Color.FromArgb(255, 226, 138);
        public static readonly Color Ivory       = Color.FromArgb(242, 234, 211);
        public static readonly Color Muted       = Color.FromArgb(172, 164, 146);
        public static readonly Color GreenOk     = Color.FromArgb(98, 224, 138);
        public static readonly Color RedWarn     = Color.FromArgb(240, 108, 90);
        public static readonly Color CyanAccent  = Color.FromArgb(108, 214, 245);
    }

    public class AmberProgressBar : Control
    {
        private int _value = 0;
        private int _maximum = 100;
        private string _overlayText = "";

        public AmberProgressBar()
        {
            this.DoubleBuffered = true;
            this.SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.UserPaint | ControlStyles.OptimizedDoubleBuffer, true);
            this.Height = 22;
        }

        public int Value
        {
            get { return _value; }
            set { _value = Math.Max(0, Math.Min(_maximum, value)); this.Invalidate(); }
        }

        public int Maximum
        {
            get { return _maximum; }
            set { _maximum = Math.Max(1, value); if (_value > _maximum) _value = _maximum; this.Invalidate(); }
        }

        public string OverlayText
        {
            get { return _overlayText; }
            set { _overlayText = value ?? ""; this.Invalidate(); }
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = e.Graphics;
            g.SmoothingMode = SmoothingMode.AntiAlias;
            Rectangle rect = new Rectangle(0, 0, this.Width - 1, this.Height - 1);

            using (SolidBrush bg = new SolidBrush(Theme.BgInput))
            {
                g.FillRectangle(bg, rect);
            }

            if (_value > 0 && _maximum > 0)
            {
                int fillW = (int)Math.Round((double)(this.Width - 2) * _value / _maximum);
                if (fillW > 0)
                {
                    Rectangle fillRect = new Rectangle(1, 1, fillW, this.Height - 2);
                    using (LinearGradientBrush grad = new LinearGradientBrush(
                        fillRect,
                        Color.FromArgb(248, 178, 66),
                        Color.FromArgb(204, 114, 28),
                        LinearGradientMode.Vertical))
                    {
                        g.FillRectangle(grad, fillRect);
                    }
                }
            }

            using (Pen border = new Pen(Theme.Bronze, 1))
            {
                g.DrawRectangle(border, rect);
            }

            if (!string.IsNullOrEmpty(_overlayText))
            {
                using (Font f = new Font("Segoe UI", 8.5f, FontStyle.Bold))
                using (SolidBrush shadow = new SolidBrush(Color.FromArgb(200, 12, 12, 16)))
                using (SolidBrush fg = new SolidBrush(Theme.Ivory))
                {
                    StringFormat sf = new StringFormat();
                    sf.Alignment = StringAlignment.Center;
                    sf.LineAlignment = StringAlignment.Center;
                    Rectangle textRect = new Rectangle(0, 0, this.Width, this.Height);
                    Rectangle shadowRect = new Rectangle(1, 1, this.Width, this.Height);
                    g.DrawString(_overlayText, f, shadow, shadowRect, sf);
                    g.DrawString(_overlayText, f, fg, textRect, sf);
                }
            }
        }
    }

    public static class UpdateEngine
    {
        public static readonly JavaScriptSerializer Json = new JavaScriptSerializer();

        static UpdateEngine()
        {
            try
            {
                // Enable TLS 1.2 (3072) and TLS 1.3 (12288) where supported by Windows
                ServicePointManager.SecurityProtocol = (SecurityProtocolType)3072 | (SecurityProtocolType)12288;
            }
            catch
            {
                ServicePointManager.SecurityProtocol = SecurityProtocolType.Tls12;
            }
            ServicePointManager.Expect100Continue = false;
        }

        public static string GetAppDir()
        {
            return AppDomain.CurrentDomain.BaseDirectory.TrimEnd('\\', '/');
        }

        public static string GetSavesDir()
        {
            return Path.Combine(
                Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData),
                "Godot", "app_userdata", "Amber Epoch");
        }

        public static string ReadLocalVersion(string appDir)
        {
            string verFile = Path.Combine(appDir, "version.txt");
            if (File.Exists(verFile))
            {
                try
                {
                    string v = File.ReadAllText(verFile, Encoding.UTF8).Trim();
                    if (!string.IsNullOrEmpty(v)) return v;
                }
                catch { }
            }
            return "v0.0.0";
        }

        public static void WriteLocalVersion(string appDir, string version)
        {
            if (string.IsNullOrEmpty(version)) return;
            File.WriteAllText(Path.Combine(appDir, "version.txt"), version.Trim() + Environment.NewLine, Encoding.UTF8);
        }

        public static UpdaterConfig LoadConfig(string configPath)
        {
            UpdaterConfig cfg = new UpdaterConfig();
            if (File.Exists(configPath))
            {
                try
                {
                    string raw = File.ReadAllText(configPath, Encoding.UTF8);
                    UpdaterConfig parsed = Json.Deserialize<UpdaterConfig>(raw);
                    if (parsed != null)
                    {
                        cfg = parsed;
                        if (string.IsNullOrEmpty(cfg.source_mode)) cfg.source_mode = "auto";
                        if (string.IsNullOrEmpty(cfg.github_repo)) cfg.github_repo = "Sil3ntAzn/Amber_EPoch";
                        if (cfg.github_token == null) cfg.github_token = "";
                        if (cfg.update_folder == null) cfg.update_folder = "";
                        if (cfg.manifest_url == null) cfg.manifest_url = "";
                    }
                }
                catch { }
            }
            return cfg;
        }

        public static void SaveConfig(string configPath, UpdaterConfig cfg)
        {
            StringBuilder sb = new StringBuilder();
            sb.AppendLine("{");
            sb.AppendLine("  \"source_mode\": " + Json.Serialize(cfg.source_mode ?? "auto") + ",");
            sb.AppendLine("  \"github_repo\": " + Json.Serialize(cfg.github_repo ?? "Sil3ntAzn/Amber_EPoch") + ",");
            sb.AppendLine("  \"github_token\": " + Json.Serialize(cfg.github_token ?? "") + ",");
            sb.AppendLine("  \"update_folder\": " + Json.Serialize(cfg.update_folder ?? "") + ",");
            sb.AppendLine("  \"manifest_url\": " + Json.Serialize(cfg.manifest_url ?? "") + ",");
            sb.AppendLine("  \"auto_check_on_launch\": " + (cfg.auto_check_on_launch ? "true" : "false") + ",");
            sb.AppendLine("  \"auto_download_and_install\": " + (cfg.auto_download_and_install ? "true" : "false") + ",");
            sb.AppendLine("  \"auto_launch_after_update\": " + (cfg.auto_launch_after_update ? "true" : "false"));
            sb.AppendLine("}");
            File.WriteAllText(configPath, sb.ToString(), Encoding.UTF8);
        }

        public static string ResolveFolderPath(string raw, string appDir)
        {
            if (string.IsNullOrEmpty(raw)) return "";
            string expanded = Environment.ExpandEnvironmentVariables(raw.Trim().Trim('"'));
            if (!Path.IsPathRooted(expanded))
            {
                try { expanded = Path.GetFullPath(Path.Combine(appDir, expanded)); }
                catch { }
            }
            return expanded;
        }

        public static int[] ParseSemVer(string v)
        {
            if (string.IsNullOrEmpty(v)) return new int[] { 0, 0, 0, 0 };
            Match m = Regex.Match(v, @"(\d+)\.(\d+)(?:\.(\d+))?(?:\.(\d+))?");
            if (!m.Success) return new int[] { 0, 0, 0, 0 };
            int a = int.Parse(m.Groups[1].Value);
            int b = int.Parse(m.Groups[2].Value);
            int c = m.Groups[3].Success ? int.Parse(m.Groups[3].Value) : 0;
            int d = m.Groups[4].Success ? int.Parse(m.Groups[4].Value) : 0;
            return new int[] { a, b, c, d };
        }

        public static int CompareVersions(string a, string b)
        {
            int[] va = ParseSemVer(a);
            int[] vb = ParseSemVer(b);
            for (int i = 0; i < 4; i++)
            {
                if (va[i] != vb[i]) return va[i].CompareTo(vb[i]);
            }
            return 0;
        }

        public static string ComputeSha256(string filePath)
        {
            using (FileStream fs = File.OpenRead(filePath))
            using (SHA256 sha = SHA256.Create())
            {
                byte[] hash = sha.ComputeHash(fs);
                StringBuilder sb = new StringBuilder(hash.Length * 2);
                for (int i = 0; i < hash.Length; i++) sb.Append(hash[i].ToString("X2"));
                return sb.ToString();
            }
        }

        public static string FormatBytes(long bytes)
        {
            if (bytes < 1024) return bytes + " B";
            if (bytes < 1024 * 1024) return (bytes / 1024.0).ToString("0.0") + " KB";
            return (bytes / (1024.0 * 1024.0)).ToString("0.00") + " MB";
        }

        public static string NormalizeDownloadUrl(string url)
        {
            if (string.IsNullOrEmpty(url)) return "";
            string u = url.Trim();
            // Convert Google Drive share link -> direct download URL
            Match gd = Regex.Match(u, @"drive\.google\.com/file/d/([^/]+)/");
            if (gd.Success)
            {
                return "https://drive.google.com/uc?export=download&id=" + gd.Groups[1].Value;
            }
            // Convert Dropbox dl=0 -> dl=1
            if (u.IndexOf("dropbox.com", StringComparison.OrdinalIgnoreCase) >= 0)
            {
                if (u.IndexOf("dl=0", StringComparison.OrdinalIgnoreCase) >= 0)
                    u = Regex.Replace(u, @"dl=0", "dl=1", RegexOptions.IgnoreCase);
                else if (u.IndexOf("dl=1", StringComparison.OrdinalIgnoreCase) < 0)
                    u += (u.IndexOf('?') >= 0 ? "&" : "?") + "dl=1";
            }
            return u;
        }

        public static UpdateInfo CheckForUpdates(UpdaterConfig cfg, string appDir)
        {
            string localVer = ReadLocalVersion(appDir);
            string mode = (cfg.source_mode ?? "auto").Trim().ToLowerInvariant();

            if (mode == "folder")
            {
                return CheckFolderSource(cfg, appDir, localVer);
            }
            if (mode == "github")
            {
                return CheckGitHubSource(cfg, appDir, localVer);
            }
            if (mode == "url")
            {
                return CheckUrlSource(cfg, appDir, localVer);
            }

            // AUTO MODE: check configured folder first (fastest for LAN/cloud-drive),
            // then GitHub Releases, then Direct URL. Pick highest version or first clean result!
            List<string> errors = new List<string>();
            UpdateInfo best = null;

            string folderPath = ResolveFolderPath(cfg.update_folder, appDir);
            if (!string.IsNullOrEmpty(folderPath) && Directory.Exists(folderPath))
            {
                UpdateInfo fInfo = CheckFolderSource(cfg, appDir, localVer);
                if (string.IsNullOrEmpty(fInfo.ErrorMessage))
                {
                    best = fInfo;
                }
                else
                {
                    errors.Add("Folder: " + fInfo.ErrorMessage);
                }
            }

            if (!string.IsNullOrEmpty(cfg.github_repo))
            {
                UpdateInfo gInfo = CheckGitHubSource(cfg, appDir, localVer);
                if (string.IsNullOrEmpty(gInfo.ErrorMessage))
                {
                    if (best == null || (gInfo.UpdateAvailable && (!best.UpdateAvailable || CompareVersions(gInfo.RemoteVersion, best.RemoteVersion) > 0)))
                    {
                        best = gInfo;
                    }
                }
                else
                {
                    errors.Add("GitHub: " + gInfo.ErrorMessage);
                }
            }

            if (!string.IsNullOrEmpty(cfg.manifest_url))
            {
                UpdateInfo uInfo = CheckUrlSource(cfg, appDir, localVer);
                if (string.IsNullOrEmpty(uInfo.ErrorMessage))
                {
                    if (best == null || (uInfo.UpdateAvailable && (!best.UpdateAvailable || CompareVersions(uInfo.RemoteVersion, best.RemoteVersion) > 0)))
                    {
                        best = uInfo;
                    }
                }
                else
                {
                    errors.Add("URL: " + uInfo.ErrorMessage);
                }
            }

            if (best != null) return best;

            return new UpdateInfo
            {
                LocalVersion = localVer,
                RemoteVersion = localVer,
                SourceKind = "auto",
                SourceLabel = "Auto",
                UpdateAvailable = false,
                ErrorMessage = errors.Count > 0
                    ? string.Join(" | ", errors.ToArray())
                    : "No update source configured. Open Settings to configure GitHub, a Shared Folder, or a URL."
            };
        }

        private static UpdateInfo CheckFolderSource(UpdaterConfig cfg, string appDir, string localVer)
        {
            string folder = ResolveFolderPath(cfg.update_folder, appDir);
            UpdateInfo info = new UpdateInfo
            {
                LocalVersion = localVer,
                RemoteVersion = localVer,
                SourceKind = "folder",
                SourceLabel = "Folder (" + folder + ")"
            };

            if (string.IsNullOrEmpty(folder))
            {
                info.ErrorMessage = "No update folder configured. Open Settings -> Browse Folder to pick one.";
                return info;
            }
            if (!Directory.Exists(folder))
            {
                info.ErrorMessage = "Update folder not reachable: " + folder;
                return info;
            }

            // Priority 1: update_manifest.json inside folder
            string manifestPath = Path.Combine(folder, "update_manifest.json");
            if (File.Exists(manifestPath))
            {
                try
                {
                    Dictionary<string, object> man = Json.Deserialize<Dictionary<string, object>>(File.ReadAllText(manifestPath, Encoding.UTF8));
                    string remVer = GetStr(man, "version", localVer);
                    string file = GetStr(man, "file", "");
                    if (string.IsNullOrEmpty(file)) file = GetStr(man, "installer_file", "");
                    string sha = GetStr(man, "sha256", "");
                    string exeSha = GetStr(man, "exe_sha256", "");
                    string notes = GetStr(man, "notes", "Updated build available in shared folder.");
                    string payload = !string.IsNullOrEmpty(file) ? Path.Combine(folder, file) : "";

                    if (!string.IsNullOrEmpty(payload) && File.Exists(payload))
                    {
                        info.RemoteVersion = remVer;
                        info.LocalFilePath = payload;
                        info.FileName = Path.GetFileName(payload);
                        info.FileSize = new FileInfo(payload).Length;
                        info.ExpectedSha256 = sha;
                        info.ExpectedExeSha256 = exeSha;
                        info.Notes = notes;
                        bool verNewer = CompareVersions(remVer, localVer) > 0;
                        bool exeDiff = false;
                        string curExe = Path.Combine(appDir, "AmberEpoch.exe");
                        if (!verNewer && !string.IsNullOrEmpty(exeSha) && File.Exists(curExe))
                        {
                            exeDiff = !string.Equals(ComputeSha256(curExe), exeSha, StringComparison.OrdinalIgnoreCase);
                        }
                        info.UpdateAvailable = verNewer || exeDiff || !File.Exists(curExe);
                        return info;
                    }
                }
                catch (Exception ex)
                {
                    info.ErrorMessage = "Invalid update_manifest.json: " + ex.Message;
                    return info;
                }
            }

            // Priority 2: Highest semantic-version AmberEpoch_*.zip inside folder
            string[] zips = Directory.GetFiles(folder, "*AmberEpoch*.zip");
            string bestZip = null;
            string bestVer = "v0.0.0";
            for (int i = 0; i < zips.Length; i++)
            {
                string zName = Path.GetFileName(zips[i]);
                if (zName.IndexOf("SpritePack", StringComparison.OrdinalIgnoreCase) >= 0) continue;
                Match m = Regex.Match(zName, @"v?\d+\.\d+(?:\.\d+)?", RegexOptions.IgnoreCase);
                string candVer = m.Success ? (m.Value.StartsWith("v", StringComparison.OrdinalIgnoreCase) ? m.Value : "v" + m.Value) : "v0.0.1";
                if (bestZip == null || CompareVersions(candVer, bestVer) > 0 ||
                    (CompareVersions(candVer, bestVer) == 0 && zName.IndexOf("Update", StringComparison.OrdinalIgnoreCase) >= 0))
                {
                    bestZip = zips[i];
                    bestVer = candVer;
                }
            }

            if (bestZip != null)
            {
                info.RemoteVersion = bestVer;
                info.LocalFilePath = bestZip;
                info.FileName = Path.GetFileName(bestZip);
                info.FileSize = new FileInfo(bestZip).Length;
                info.Notes = "Found release archive " + info.FileName + " in shared folder.";
                string curExe = Path.Combine(appDir, "AmberEpoch.exe");
                info.UpdateAvailable = CompareVersions(bestVer, localVer) > 0 || !File.Exists(curExe);
                return info;
            }

            // Priority 3: Direct AmberEpoch.exe dropped in folder (checks version.txt or SHA-256)
            string directExe = Path.Combine(folder, "AmberEpoch.exe");
            if (File.Exists(directExe))
            {
                string folderVer = localVer;
                string folderVerFile = Path.Combine(folder, "version.txt");
                if (File.Exists(folderVerFile))
                {
                    try { folderVer = File.ReadAllText(folderVerFile, Encoding.UTF8).Trim(); }
                    catch { }
                }
                string folderHash = ComputeSha256(directExe);
                string localExe = Path.Combine(appDir, "AmberEpoch.exe");
                bool differs = !File.Exists(localExe) ||
                    !string.Equals(ComputeSha256(localExe), folderHash, StringComparison.OrdinalIgnoreCase);

                info.RemoteVersion = (CompareVersions(folderVer, localVer) > 0) ? folderVer : (differs ? localVer + " (New Build)" : localVer);
                info.LocalFilePath = directExe;
                info.FileName = "AmberEpoch.exe";
                info.FileSize = new FileInfo(directExe).Length;
                info.ExpectedSha256 = folderHash;
                info.ExpectedExeSha256 = folderHash;
                info.Notes = "Direct AmberEpoch.exe detected in folder (SHA-256: " + folderHash.Substring(0, 12) + "...).";
                info.UpdateAvailable = differs;
                return info;
            }

            info.ErrorMessage = "No update_manifest.json, AmberEpoch_*.zip, or AmberEpoch.exe found in: " + folder;
            return info;
        }

        private static UpdateInfo CheckGitHubSource(UpdaterConfig cfg, string appDir, string localVer)
        {
            string repo = (cfg.github_repo ?? "").Trim().Trim('/');
            UpdateInfo info = new UpdateInfo
            {
                LocalVersion = localVer,
                RemoteVersion = localVer,
                SourceKind = "github",
                SourceLabel = "GitHub (" + repo + ")"
            };

            if (string.IsNullOrEmpty(repo) || repo.IndexOf('/') < 0)
            {
                info.ErrorMessage = "Invalid GitHub repo format. Expected owner/repo (e.g. Sil3ntAzn/Amber_EPoch).";
                return info;
            }

            string apiUrl = "https://api.github.com/repos/" + repo + "/releases/latest";
            try
            {
                string jsonText = HttpGetString(apiUrl, cfg.github_token, "application/vnd.github+json");
                Dictionary<string, object> rel = Json.Deserialize<Dictionary<string, object>>(jsonText);
                string tag = GetStr(rel, "tag_name", localVer);
                string body = GetStr(rel, "body", "");
                info.RemoteVersion = tag;
                info.Notes = string.IsNullOrEmpty(body) ? ("GitHub Release " + tag) : body;

                object[] assets = GetArray(rel, "assets");
                Dictionary<string, object> manifestAsset = null;
                Dictionary<string, object> payloadAsset = null;

                // Scan for update_manifest.json first
                for (int i = 0; i < assets.Length; i++)
                {
                    Dictionary<string, object> a = assets[i] as Dictionary<string, object>;
                    if (a == null) continue;
                    string name = GetStr(a, "name", "");
                    if (string.Equals(name, "update_manifest.json", StringComparison.OrdinalIgnoreCase))
                    {
                        manifestAsset = a;
                        break;
                    }
                }

                string preferredAssetName = "";
                if (manifestAsset != null)
                {
                    try
                    {
                        bool hasTok = !string.IsNullOrEmpty(cfg.github_token);
                        string mUrl = hasTok ? GetStr(manifestAsset, "url", "") : GetStr(manifestAsset, "browser_download_url", "");
                        string mText = HttpGetString(mUrl, hasTok ? cfg.github_token : "", hasTok ? "application/octet-stream" : "*/*");
                        Dictionary<string, object> man = Json.Deserialize<Dictionary<string, object>>(mText);
                        preferredAssetName = GetStr(man, "file", "");
                        info.ExpectedSha256 = GetStr(man, "sha256", "");
                        info.ExpectedExeSha256 = GetStr(man, "exe_sha256", "");
                        string mNotes = GetStr(man, "notes", "");
                        if (!string.IsNullOrEmpty(mNotes) && string.IsNullOrEmpty(body)) info.Notes = mNotes;
                    }
                    catch { }
                }

                // Pick best payload asset
                int bestScore = -1;
                for (int i = 0; i < assets.Length; i++)
                {
                    Dictionary<string, object> a = assets[i] as Dictionary<string, object>;
                    if (a == null) continue;
                    string name = GetStr(a, "name", "");
                    if (name.IndexOf("SpritePack", StringComparison.OrdinalIgnoreCase) >= 0) continue;
                    int score = -1;
                    if (!string.IsNullOrEmpty(preferredAssetName) && string.Equals(name, preferredAssetName, StringComparison.OrdinalIgnoreCase))
                        score = 100;
                    else if (name.EndsWith("_Update.zip", StringComparison.OrdinalIgnoreCase))
                        score = 90;
                    else if (name.StartsWith("AmberEpoch", StringComparison.OrdinalIgnoreCase) && name.EndsWith(".zip", StringComparison.OrdinalIgnoreCase) && name.IndexOf("Installer", StringComparison.OrdinalIgnoreCase) < 0)
                        score = 80;
                    else if (name.StartsWith("AmberEpoch", StringComparison.OrdinalIgnoreCase) && name.EndsWith(".zip", StringComparison.OrdinalIgnoreCase))
                        score = 70;
                    else if (string.Equals(name, "AmberEpoch.exe", StringComparison.OrdinalIgnoreCase))
                        score = 60;

                    if (score > bestScore)
                    {
                        bestScore = score;
                        payloadAsset = a;
                    }
                }

                if (payloadAsset == null)
                {
                    info.ErrorMessage = "Release " + tag + " has no downloadable AmberEpoch ZIP/EXE asset.";
                    return info;
                }

                bool useAuth = !string.IsNullOrEmpty(cfg.github_token);
                info.FileName = GetStr(payloadAsset, "name", "AmberEpoch.zip");
                info.DownloadUrl = useAuth ? GetStr(payloadAsset, "url", "") : GetStr(payloadAsset, "browser_download_url", "");
                info.UseGitHubAssetAuth = useAuth;
                info.FileSize = GetLong(payloadAsset, "size", 0);

                string curExe = Path.Combine(appDir, "AmberEpoch.exe");
                bool verNewer = CompareVersions(tag, localVer) > 0;
                bool hashDiff = false;
                if (!verNewer && !string.IsNullOrEmpty(info.ExpectedExeSha256) && File.Exists(curExe))
                {
                    hashDiff = !string.Equals(ComputeSha256(curExe), info.ExpectedExeSha256, StringComparison.OrdinalIgnoreCase);
                }
                info.UpdateAvailable = verNewer || hashDiff || !File.Exists(curExe);
                return info;
            }
            catch (WebException wex)
            {
                HttpWebResponse resp = wex.Response as HttpWebResponse;
                if (resp != null && (resp.StatusCode == HttpStatusCode.NotFound || resp.StatusCode == HttpStatusCode.Unauthorized))
                {
                    if (string.IsNullOrEmpty(cfg.github_token))
                    {
                        info.ErrorMessage = "GitHub repo is private or release not public (" + (int)resp.StatusCode + "). Make repo public, enter a read-only GitHub Token in Settings, or use a Shared Folder / Direct URL.";
                    }
                    else
                    {
                        info.ErrorMessage = "GitHub access denied (" + (int)resp.StatusCode + "). Verify your GitHub token has Contents: Read-only access to " + repo + ".";
                    }
                }
                else
                {
                    info.ErrorMessage = "Could not reach GitHub: " + wex.Message;
                }
                return info;
            }
            catch (Exception ex)
            {
                info.ErrorMessage = "GitHub check failed: " + ex.Message;
                return info;
            }
        }

        private static UpdateInfo CheckUrlSource(UpdaterConfig cfg, string appDir, string localVer)
        {
            string rawUrl = NormalizeDownloadUrl(cfg.manifest_url);
            UpdateInfo info = new UpdateInfo
            {
                LocalVersion = localVer,
                RemoteVersion = localVer,
                SourceKind = "url",
                SourceLabel = "Direct URL"
            };

            if (string.IsNullOrEmpty(rawUrl))
            {
                info.ErrorMessage = "No Direct URL configured. Open Settings to paste a manifest.json or download URL.";
                return info;
            }

            try
            {
                if (rawUrl.EndsWith(".json", StringComparison.OrdinalIgnoreCase))
                {
                    string jsonText = HttpGetString(rawUrl, "", "application/json");
                    Dictionary<string, object> man = Json.Deserialize<Dictionary<string, object>>(jsonText);
                    string remVer = GetStr(man, "version", localVer);
                    string dl = NormalizeDownloadUrl(GetStr(man, "download_url", ""));
                    string file = GetStr(man, "file", "AmberEpoch_Update.zip");
                    if (string.IsNullOrEmpty(dl) && !string.IsNullOrEmpty(file))
                    {
                        Uri baseUri = new Uri(rawUrl);
                        dl = new Uri(baseUri, file).ToString();
                    }
                    info.RemoteVersion = remVer;
                    info.DownloadUrl = dl;
                    info.FileName = !string.IsNullOrEmpty(file) ? Path.GetFileName(file) : "AmberEpoch_Update.zip";
                    info.ExpectedSha256 = GetStr(man, "sha256", "");
                    info.ExpectedExeSha256 = GetStr(man, "exe_sha256", "");
                    info.FileSize = GetLong(man, "size", 0);
                    info.Notes = GetStr(man, "notes", "Update available from manifest URL.");
                    string curExe = Path.Combine(appDir, "AmberEpoch.exe");
                    info.UpdateAvailable = CompareVersions(remVer, localVer) > 0 || !File.Exists(curExe);
                    return info;
                }
                else
                {
                    info.DownloadUrl = rawUrl;
                    info.FileName = rawUrl.EndsWith(".exe", StringComparison.OrdinalIgnoreCase) ? "AmberEpoch.exe" : "AmberEpoch_Update.zip";
                    info.RemoteVersion = "Latest (Direct Link)";
                    info.Notes = "Direct download link configured. Click Update to fetch the latest file.";
                    info.UpdateAvailable = true;
                    return info;
                }
            }
            catch (Exception ex)
            {
                info.ErrorMessage = "URL check failed: " + ex.Message;
                return info;
            }
        }

        public static string HttpGetString(string url, string bearerToken, string acceptHeader)
        {
            HttpWebRequest req = (HttpWebRequest)WebRequest.Create(url);
            req.Method = "GET";
            req.UserAgent = "AmberEpochLauncher/1.0";
            req.Timeout = 15000;
            req.ReadWriteTimeout = 15000;
            if (!string.IsNullOrEmpty(acceptHeader)) req.Accept = acceptHeader;
            if (!string.IsNullOrEmpty(bearerToken))
            {
                req.Headers["Authorization"] = "Bearer " + bearerToken.Trim();
                // Handle GitHub API -> signed blob redirect without leaking Auth header
                req.AllowAutoRedirect = false;
            }

            using (HttpWebResponse resp = (HttpWebResponse)req.GetResponse())
            {
                if ((int)resp.StatusCode >= 300 && (int)resp.StatusCode < 400 && !string.IsNullOrEmpty(resp.Headers["Location"]))
                {
                    string loc = resp.Headers["Location"];
                    return HttpGetString(loc, "", "*/*");
                }
                using (Stream st = resp.GetResponseStream())
                using (StreamReader sr = new StreamReader(st, Encoding.UTF8))
                {
                    return sr.ReadToEnd();
                }
            }
        }

        public static void ApplyUpdate(
            UpdateInfo info,
            UpdaterConfig cfg,
            string appDir,
            Action<int, string> onProgress,
            Func<bool> isCancelled)
        {
            // Ensure AmberEpoch.exe is not currently running
            Process[] running = Process.GetProcessesByName("AmberEpoch");
            if (running != null && running.Length > 0)
            {
                throw new InvalidOperationException("AmberEpoch.exe is currently running. Please close the game before updating.");
            }

            string stagingDir = Path.Combine(appDir, "_update_staging");
            if (Directory.Exists(stagingDir))
            {
                try { Directory.Delete(stagingDir, true); }
                catch { }
            }
            Directory.CreateDirectory(stagingDir);

            string payloadName = string.IsNullOrEmpty(info.FileName) ? "update_payload.zip" : info.FileName;
            string stagedPayload = Path.Combine(stagingDir, payloadName);

            try
            {
                // 1. Acquire payload (Copy from folder OR Download from HTTP/GitHub)
                if (info.SourceKind == "folder")
                {
                    CopyFileWithProgress(info.LocalFilePath, stagedPayload, onProgress, isCancelled);
                }
                else
                {
                    string tok = info.UseGitHubAssetAuth ? cfg.github_token : "";
                    string acc = info.UseGitHubAssetAuth ? "application/octet-stream" : "*/*";
                    DownloadFileWithProgress(info.DownloadUrl, stagedPayload, tok, acc, info.FileSize, onProgress, isCancelled);
                }

                if (isCancelled != null && isCancelled())
                    throw new OperationCanceledException("Update canceled.");

                // 2. Verify payload SHA-256 if provided
                if (!string.IsNullOrEmpty(info.ExpectedSha256))
                {
                    if (onProgress != null) onProgress(86, "Verifying SHA-256 integrity...");
                    string actualSha = ComputeSha256(stagedPayload);
                    if (!string.Equals(actualSha, info.ExpectedSha256, StringComparison.OrdinalIgnoreCase))
                    {
                        throw new InvalidDataException("SHA-256 checksum mismatch! Expected " + info.ExpectedSha256 + " but got " + actualSha + ".");
                    }
                }

                // 3. Extract ZIP or prepare direct EXE
                string sourceRoot = stagingDir;
                if (stagedPayload.EndsWith(".zip", StringComparison.OrdinalIgnoreCase))
                {
                    if (onProgress != null) onProgress(90, "Extracting update archive...");
                    string extractDir = Path.Combine(stagingDir, "extract");
                    ZipFile.ExtractToDirectory(stagedPayload, extractDir);

                    // Find AmberEpoch.exe inside extracted archive (supports root or single nested folder)
                    string[] foundExes = Directory.GetFiles(extractDir, "AmberEpoch.exe", SearchOption.AllDirectories);
                    if (foundExes.Length == 0)
                    {
                        throw new InvalidDataException("Update archive does not contain AmberEpoch.exe.");
                    }
                    sourceRoot = Path.GetDirectoryName(foundExes[0]);
                }

                string newExe = Path.Combine(sourceRoot, "AmberEpoch.exe");
                if (!File.Exists(newExe))
                {
                    throw new FileNotFoundException("Updated AmberEpoch.exe not found after staging.");
                }

                if (!string.IsNullOrEmpty(info.ExpectedExeSha256))
                {
                    if (onProgress != null) onProgress(93, "Verifying game executable hash...");
                    string actualExeSha = ComputeSha256(newExe);
                    if (!string.Equals(actualExeSha, info.ExpectedExeSha256, StringComparison.OrdinalIgnoreCase))
                    {
                        throw new InvalidDataException("AmberEpoch.exe SHA-256 mismatch!");
                    }
                }

                // 4. Atomic safe swap of AmberEpoch.exe (with automatic rollback on error)
                if (onProgress != null) onProgress(96, "Installing updated game files...");
                string liveExe = Path.Combine(appDir, "AmberEpoch.exe");
                string bakExe  = Path.Combine(appDir, "AmberEpoch.exe.bak");
                if (File.Exists(bakExe)) File.Delete(bakExe);

                try
                {
                    if (File.Exists(liveExe)) File.Move(liveExe, bakExe);
                    File.Copy(newExe, liveExe, true);
                }
                catch
                {
                    // Automatic rollback
                    if (!File.Exists(liveExe) && File.Exists(bakExe))
                    {
                        try { File.Move(bakExe, liveExe); } catch { }
                    }
                    throw;
                }

                // Update bundled 244k sprite archive (ported_dex_sprites.pak) if shipped in this update
                string newPak = Path.Combine(sourceRoot, "ported_dex_sprites.pak");
                if (File.Exists(newPak))
                {
                    string livePak = Path.Combine(appDir, "ported_dex_sprites.pak");
                    bool needsPakCopy = !File.Exists(livePak);
                    if (!needsPakCopy)
                    {
                        try
                        {
                            FileInfo nf = new FileInfo(newPak);
                            FileInfo lf = new FileInfo(livePak);
                            if (nf.Length != lf.Length ||
                                !string.Equals(ComputeSha256(newPak), ComputeSha256(livePak), StringComparison.OrdinalIgnoreCase))
                            {
                                needsPakCopy = true;
                            }
                        }
                        catch { needsPakCopy = true; }
                    }
                    if (needsPakCopy)
                    {
                        if (onProgress != null) onProgress(97, "Installing bundled 244k sprite library (ported_dex_sprites.pak)...");
                        string tmpPak = Path.Combine(appDir, "ported_dex_sprites.pak.tmp");
                        try
                        {
                            if (File.Exists(tmpPak)) File.Delete(tmpPak);
                            File.Copy(newPak, tmpPak, true);
                            if (File.Exists(livePak)) File.Delete(livePak);
                            File.Move(tmpPak, livePak);
                        }
                        catch
                        {
                            try { if (File.Exists(tmpPak)) File.Delete(tmpPak); } catch { }
                            throw;
                        }
                    }
                }

                // Update auxiliary files cleanly (NEVER overwrite user's updater_config.json!)
                string[] auxFiles = new string[] { "README.txt", "app_icon.ico", "Uninstall_AmberEpoch.exe", "Install_AmberEpoch.exe" };
                for (int i = 0; i < auxFiles.Length; i++)
                {
                    string srcAux = Path.Combine(sourceRoot, auxFiles[i]);
                    if (File.Exists(srcAux))
                    {
                        try { File.Copy(srcAux, Path.Combine(appDir, auxFiles[i]), true); }
                        catch { }
                    }
                }

                // Stage launcher self-update if a newer AmberEpochLauncher.exe was bundled
                string newLauncher = Path.Combine(sourceRoot, "AmberEpochLauncher.exe");
                string liveLauncher = Path.Combine(appDir, "AmberEpochLauncher.exe");
                if (File.Exists(newLauncher) && File.Exists(liveLauncher))
                {
                    try
                    {
                        if (!string.Equals(ComputeSha256(newLauncher), ComputeSha256(liveLauncher), StringComparison.OrdinalIgnoreCase))
                        {
                            File.Copy(newLauncher, Path.Combine(appDir, "AmberEpochLauncher.exe.new"), true);
                        }
                    }
                    catch { }
                }

                // Persist new version string
                string versionToWrite = info.RemoteVersion;
                string stagedVerFile = Path.Combine(sourceRoot, "version.txt");
                if (File.Exists(stagedVerFile))
                {
                    string sv = File.ReadAllText(stagedVerFile, Encoding.UTF8).Trim();
                    if (!string.IsNullOrEmpty(sv)) versionToWrite = sv;
                }
                if (!string.IsNullOrEmpty(versionToWrite) && versionToWrite.IndexOf("Direct Link", StringComparison.OrdinalIgnoreCase) < 0)
                {
                    WriteLocalVersion(appDir, versionToWrite.Replace(" (New Build)", "").Trim());
                }

                // Remove backup after verified swap
                if (File.Exists(bakExe))
                {
                    try { File.Delete(bakExe); } catch { }
                }
                if (onProgress != null) onProgress(100, "Update installed cleanly!");
            }
            finally
            {
                try
                {
                    if (Directory.Exists(stagingDir)) Directory.Delete(stagingDir, true);
                }
                catch { }
            }
        }

        private static void CopyFileWithProgress(string src, string dst, Action<int, string> onProgress, Func<bool> isCancelled)
        {
            long total = new FileInfo(src).Length;
            long copied = 0;
            byte[] buf = new byte[65536];
            DateTime lastUi = DateTime.MinValue;

            using (FileStream input = File.OpenRead(src))
            using (FileStream output = File.Create(dst))
            {
                int read;
                while ((read = input.Read(buf, 0, buf.Length)) > 0)
                {
                    if (isCancelled != null && isCancelled())
                        throw new OperationCanceledException("Update canceled.");
                    output.Write(buf, 0, read);
                    copied += read;
                    if (onProgress != null && (DateTime.UtcNow - lastUi).TotalMilliseconds > 80)
                    {
                        lastUi = DateTime.UtcNow;
                        int pct = total > 0 ? (int)Math.Min(84, (copied * 84) / total) : 40;
                        onProgress(pct, "Copying from folder... " + FormatBytes(copied) + " / " + FormatBytes(total));
                    }
                }
            }
        }

        private static void DownloadFileWithProgress(
            string url,
            string dst,
            string bearerToken,
            string acceptHeader,
            long hintSize,
            Action<int, string> onProgress,
            Func<bool> isCancelled)
        {
            HttpWebRequest req = (HttpWebRequest)WebRequest.Create(url);
            req.Method = "GET";
            req.UserAgent = "AmberEpochLauncher/1.0";
            req.Timeout = 30000;
            req.ReadWriteTimeout = 60000;
            if (!string.IsNullOrEmpty(acceptHeader)) req.Accept = acceptHeader;
            if (!string.IsNullOrEmpty(bearerToken))
            {
                req.Headers["Authorization"] = "Bearer " + bearerToken.Trim();
                req.AllowAutoRedirect = false;
            }

            using (HttpWebResponse resp = (HttpWebResponse)req.GetResponse())
            {
                if ((int)resp.StatusCode >= 300 && (int)resp.StatusCode < 400 && !string.IsNullOrEmpty(resp.Headers["Location"]))
                {
                    // Follow signed blob redirect WITHOUT forwarding GitHub Bearer Authorization header!
                    string loc = resp.Headers["Location"];
                    DownloadFileWithProgress(loc, dst, "", "*/*", hintSize, onProgress, isCancelled);
                    return;
                }

                long total = resp.ContentLength > 0 ? resp.ContentLength : hintSize;
                long received = 0;
                byte[] buf = new byte[65536];
                DateTime start = DateTime.UtcNow;
                DateTime lastUi = DateTime.MinValue;

                using (Stream input = resp.GetResponseStream())
                using (FileStream output = File.Create(dst))
                {
                    int read;
                    while ((read = input.Read(buf, 0, buf.Length)) > 0)
                    {
                        if (isCancelled != null && isCancelled())
                            throw new OperationCanceledException("Download canceled.");
                        output.Write(buf, 0, read);
                        received += read;
                        if (onProgress != null && (DateTime.UtcNow - lastUi).TotalMilliseconds > 100)
                        {
                            lastUi = DateTime.UtcNow;
                            double secs = Math.Max(0.1, (DateTime.UtcNow - start).TotalSeconds);
                            double mbps = (received / (1024.0 * 1024.0)) / secs;
                            int pct = total > 0 ? (int)Math.Min(84, (received * 84) / total) : 40;
                            string sizeTxt = total > 0
                                ? (FormatBytes(received) + " / " + FormatBytes(total))
                                : FormatBytes(received);
                            onProgress(pct, "Downloading... " + sizeTxt + " (" + mbps.ToString("0.0") + " MB/s)");
                        }
                    }
                }
            }
        }

        private static string GetStr(Dictionary<string, object> dict, string key, string fallback)
        {
            if (dict == null || !dict.ContainsKey(key) || dict[key] == null) return fallback;
            return Convert.ToString(dict[key]);
        }

        private static long GetLong(Dictionary<string, object> dict, string key, long fallback)
        {
            if (dict == null || !dict.ContainsKey(key) || dict[key] == null) return fallback;
            long v;
            return long.TryParse(Convert.ToString(dict[key]), out v) ? v : fallback;
        }

        private static object[] GetArray(Dictionary<string, object> dict, string key)
        {
            if (dict == null || !dict.ContainsKey(key) || dict[key] == null) return new object[0];
            object[] arr = dict[key] as object[];
            if (arr != null) return arr;
            System.Collections.ArrayList al = dict[key] as System.Collections.ArrayList;
            if (al != null) return al.ToArray();
            return new object[0];
        }

        public static void ScheduleLauncherSelfSwapIfStaged(string appDir)
        {
            string staged = Path.Combine(appDir, "AmberEpochLauncher.exe.new");
            string live   = Path.Combine(appDir, "AmberEpochLauncher.exe");
            if (!File.Exists(staged)) return;
            try
            {
                string cmd = "/c ping 127.0.0.1 -n 2 >nul & move /y \"" + staged + "\" \"" + live + "\" >nul 2>&1";
                ProcessStartInfo psi = new ProcessStartInfo("cmd.exe", cmd);
                psi.WindowStyle = ProcessWindowStyle.Hidden;
                psi.CreateNoWindow = true;
                psi.UseShellExecute = false;
                Process.Start(psi);
            }
            catch { }
        }
    }

    public class SettingsDialog : Form
    {
        private UpdaterConfig _cfg;
        private ComboBox _cboSource;
        private TextBox _txtRepo;
        private TextBox _txtToken;
        private CheckBox _chkShowToken;
        private TextBox _txtFolder;
        private TextBox _txtUrl;
        private CheckBox _chkAutoCheck;
        private CheckBox _chkAutoDownload;
        private CheckBox _chkAutoLaunch;

        public SettingsDialog(UpdaterConfig cfg, Icon appIcon)
        {
            _cfg = cfg;
            this.Text = "Amber Epoch — Update Settings";
            this.Size = new Size(540, 445);
            this.FormBorderStyle = FormBorderStyle.FixedDialog;
            this.MaximizeBox = false;
            this.MinimizeBox = false;
            this.StartPosition = FormStartPosition.CenterParent;
            this.BackColor = Theme.BgDeep;
            this.ForeColor = Theme.Ivory;
            this.Font = new Font("Segoe UI", 9f);
            if (appIcon != null) this.Icon = appIcon;

            int y = 14;
            AddLabel("Update Source Mode:", 16, y, 160, true);
            _cboSource = new ComboBox();
            _cboSource.DropDownStyle = ComboBoxStyle.DropDownList;
            _cboSource.BackColor = Theme.BgInput;
            _cboSource.ForeColor = Theme.Ivory;
            _cboSource.FlatStyle = FlatStyle.Flat;
            _cboSource.Items.AddRange(new object[] {
                "auto   — Smart Auto (Shared Folder + GitHub + URL)",
                "github — GitHub Releases Only",
                "folder — Shared / Local / Cloud Folder Only",
                "url    — Direct Manifest / Download URL Only"
            });
            string m = (_cfg.source_mode ?? "auto").ToLowerInvariant();
            _cboSource.SelectedIndex = (m == "github") ? 1 : (m == "folder") ? 2 : (m == "url") ? 3 : 0;
            _cboSource.SetBounds(16, y + 20, 492, 24);
            this.Controls.Add(_cboSource);
            y += 54;

            AddLabel("GitHub Repository (owner/repo):", 16, y, 260, true);
            _txtRepo = AddTextBox(_cfg.github_repo, 16, y + 20, 492);
            y += 52;

            AddLabel("GitHub Token (optional — only needed if repo is Private):", 16, y, 420, true);
            _txtToken = AddTextBox(_cfg.github_token, 16, y + 20, 412);
            _txtToken.UseSystemPasswordChar = true;
            _chkShowToken = new CheckBox();
            _chkShowToken.Text = "Show";
            _chkShowToken.ForeColor = Theme.Muted;
            _chkShowToken.SetBounds(436, y + 22, 72, 20);
            _chkShowToken.CheckedChanged += delegate { _txtToken.UseSystemPasswordChar = !_chkShowToken.Checked; };
            this.Controls.Add(_chkShowToken);
            y += 52;

            AddLabel("Shared / Local / Cloud-Synced Folder (OneDrive, Google Drive, USB, LAN):", 16, y, 480, true);
            _txtFolder = AddTextBox(_cfg.update_folder, 16, y + 20, 404);
            Button btnBrowse = MakeButton("Browse...", 426, y + 19, 82, 24, Theme.BgCard, Theme.Ivory);
            btnBrowse.Click += delegate
            {
                using (FolderBrowserDialog fbd = new FolderBrowserDialog())
                {
                    fbd.Description = "Select a local, cloud-synced (Google Drive/OneDrive), USB, or network update folder for Amber Epoch";
                    if (Directory.Exists(_txtFolder.Text)) fbd.SelectedPath = _txtFolder.Text;
                    if (fbd.ShowDialog(this) == DialogResult.OK)
                    {
                        _txtFolder.Text = fbd.SelectedPath;
                    }
                }
            };
            this.Controls.Add(btnBrowse);
            y += 52;

            AddLabel("Direct Manifest / Download URL (optional — manifest.json, Dropbox, Drive, Web):", 16, y, 492, true);
            _txtUrl = AddTextBox(_cfg.manifest_url, 16, y + 20, 492);
            y += 54;

            _chkAutoCheck = AddCheckBox("Automatically check for updates when launcher opens", _cfg.auto_check_on_launch, 16, y);
            y += 24;
            _chkAutoDownload = AddCheckBox("Automatically download & install updates when available", _cfg.auto_download_and_install, 16, y);
            y += 24;
            _chkAutoLaunch = AddCheckBox("Automatically launch Amber Epoch right after updating", _cfg.auto_launch_after_update, 16, y);
            y += 34;

            Button btnSaves = MakeButton("Open Saves Folder", 16, y, 136, 30, Theme.BgCard, Theme.Ivory);
            btnSaves.Click += delegate
            {
                string sd = UpdateEngine.GetSavesDir();
                Directory.CreateDirectory(sd);
                Process.Start("explorer.exe", sd);
            };
            this.Controls.Add(btnSaves);

            Button btnCancel = MakeButton("Cancel", 334, y, 82, 30, Theme.BgCard, Theme.Ivory);
            btnCancel.DialogResult = DialogResult.Cancel;
            this.Controls.Add(btnCancel);

            Button btnSave = MakeButton("Save", 424, y, 84, 30, Theme.Amber, Theme.BgDeep);
            btnSave.Font = new Font("Segoe UI", 9f, FontStyle.Bold);
            btnSave.Click += delegate
            {
                string[] modes = new string[] { "auto", "github", "folder", "url" };
                _cfg.source_mode = modes[Math.Max(0, _cboSource.SelectedIndex)];
                _cfg.github_repo = _txtRepo.Text.Trim();
                _cfg.github_token = _txtToken.Text.Trim();
                _cfg.update_folder = _txtFolder.Text.Trim();
                _cfg.manifest_url = _txtUrl.Text.Trim();
                _cfg.auto_check_on_launch = _chkAutoCheck.Checked;
                _cfg.auto_download_and_install = _chkAutoDownload.Checked;
                _cfg.auto_launch_after_update = _chkAutoLaunch.Checked;
                this.DialogResult = DialogResult.OK;
                this.Close();
            };
            this.Controls.Add(btnSave);
            this.AcceptButton = btnSave;
            this.CancelButton = btnCancel;
        }

        private void AddLabel(string text, int x, int y, int w, bool bold)
        {
            Label lbl = new Label();
            lbl.Text = text;
            lbl.ForeColor = bold ? Theme.AmberBright : Theme.Ivory;
            lbl.Font = new Font("Segoe UI", 8.5f, bold ? FontStyle.Bold : FontStyle.Regular);
            lbl.SetBounds(x, y, w, 18);
            this.Controls.Add(lbl);
        }

        private TextBox AddTextBox(string value, int x, int y, int w)
        {
            TextBox tb = new TextBox();
            tb.Text = value ?? "";
            tb.BackColor = Theme.BgInput;
            tb.ForeColor = Theme.Ivory;
            tb.BorderStyle = BorderStyle.FixedSingle;
            tb.SetBounds(x, y, w, 23);
            this.Controls.Add(tb);
            return tb;
        }

        private CheckBox AddCheckBox(string text, bool checkedVal, int x, int y)
        {
            CheckBox cb = new CheckBox();
            cb.Text = text;
            cb.Checked = checkedVal;
            cb.ForeColor = Theme.Ivory;
            cb.SetBounds(x, y, 480, 22);
            this.Controls.Add(cb);
            return cb;
        }

        private Button MakeButton(string text, int x, int y, int w, int h, Color bg, Color fg)
        {
            Button b = new Button();
            b.Text = text;
            b.SetBounds(x, y, w, h);
            b.FlatStyle = FlatStyle.Flat;
            b.FlatAppearance.BorderColor = Theme.Bronze;
            b.FlatAppearance.BorderSize = 1;
            b.BackColor = bg;
            b.ForeColor = fg;
            b.Cursor = Cursors.Hand;
            return b;
        }
    }

    public class LauncherForm : Form
    {
        private string _appDir;
        private string _configPath;
        private UpdaterConfig _cfg;
        private UpdateInfo _lastInfo;
        private volatile bool _isBusy = false;
        private volatile bool _cancelRequested = false;

        private Label _lblVersion;
        private Label _lblSource;
        private Label _lblStatus;
        private TextBox _txtNotes;
        private AmberProgressBar _progress;
        private Button _btnPlay;
        private Button _btnUpdate;
        private Button _btnSettings;
        private Button _btnSaves;

        public LauncherForm(string appDir, string configPath)
        {
            _appDir = appDir;
            _configPath = configPath;
            _cfg = UpdateEngine.LoadConfig(_configPath);

            this.Text = "Amber Epoch — Launcher & Auto-Updater";
            this.Size = new Size(580, 412);
            this.FormBorderStyle = FormBorderStyle.FixedSingle;
            this.MaximizeBox = false;
            this.StartPosition = FormStartPosition.CenterScreen;
            this.BackColor = Theme.BgDeep;
            this.ForeColor = Theme.Ivory;
            this.Font = new Font("Segoe UI", 9.5f);

            string icoPath = Path.Combine(_appDir, "app_icon.ico");
            if (File.Exists(icoPath))
            {
                try { this.Icon = new Icon(icoPath); } catch { }
            }
            else
            {
                try { this.Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath); } catch { }
            }

            BuildUi();
            RefreshHeaderInfo();

            this.Shown += delegate
            {
                if (_cfg.auto_check_on_launch)
                {
                    StartCheckAsync(true);
                }
                else
                {
                    SetStatus("Ready to play. Click 'Check Updates' anytime to scan for new releases.", Theme.Muted);
                }
            };

            this.FormClosed += delegate
            {
                UpdateEngine.ScheduleLauncherSelfSwapIfStaged(_appDir);
            };
        }

        private void BuildUi()
        {
            // Header Banner
            Panel header = new Panel();
            header.BackColor = Theme.BgCard;
            header.SetBounds(0, 0, 580, 82);
            header.Paint += delegate(object s, PaintEventArgs e)
            {
                using (Pen p = new Pen(Theme.Bronze, 2))
                {
                    e.Graphics.DrawLine(p, 0, header.Height - 1, header.Width, header.Height - 1);
                }
            };
            this.Controls.Add(header);

            PictureBox pic = new PictureBox();
            pic.SetBounds(18, 15, 52, 52);
            pic.SizeMode = PictureBoxSizeMode.Zoom;
            if (this.Icon != null) pic.Image = this.Icon.ToBitmap();
            header.Controls.Add(pic);

            Label lblTitle = new Label();
            lblTitle.Text = "AMBER EPOCH";
            lblTitle.Font = new Font("Segoe UI", 16f, FontStyle.Bold);
            lblTitle.ForeColor = Theme.AmberBright;
            lblTitle.SetBounds(82, 14, 290, 30);
            header.Controls.Add(lblTitle);

            Label lblSub = new Label();
            lblSub.Text = "Prehistoric HD-2D RPG  •  Auto-Updating Launcher";
            lblSub.Font = new Font("Segoe UI", 8.5f);
            lblSub.ForeColor = Theme.Muted;
            lblSub.SetBounds(84, 46, 330, 18);
            header.Controls.Add(lblSub);

            _lblVersion = new Label();
            _lblVersion.Font = new Font("Segoe UI", 9.5f, FontStyle.Bold);
            _lblVersion.ForeColor = Theme.GreenOk;
            _lblVersion.TextAlign = ContentAlignment.MiddleRight;
            _lblVersion.SetBounds(400, 18, 152, 22);
            header.Controls.Add(_lblVersion);

            _lblSource = new Label();
            _lblSource.Font = new Font("Segoe UI", 8f);
            _lblSource.ForeColor = Theme.CyanAccent;
            _lblSource.TextAlign = ContentAlignment.MiddleRight;
            _lblSource.SetBounds(360, 44, 192, 18);
            header.Controls.Add(_lblSource);

            // Status & Notes Panel
            Panel card = new Panel();
            card.BackColor = Theme.BgCard;
            card.SetBounds(18, 98, 528, 198);
            card.Paint += delegate(object s, PaintEventArgs e)
            {
                using (Pen p = new Pen(Theme.Bronze, 1))
                {
                    e.Graphics.DrawRectangle(p, 0, 0, card.Width - 1, card.Height - 1);
                }
            };
            this.Controls.Add(card);

            _lblStatus = new Label();
            _lblStatus.Text = "Checking update source...";
            _lblStatus.Font = new Font("Segoe UI", 9.5f, FontStyle.Bold);
            _lblStatus.ForeColor = Theme.Ivory;
            _lblStatus.SetBounds(14, 12, 500, 22);
            card.Controls.Add(_lblStatus);

            _txtNotes = new TextBox();
            _txtNotes.Multiline = true;
            _txtNotes.ReadOnly = true;
            _txtNotes.ScrollBars = ScrollBars.Vertical;
            _txtNotes.BackColor = Theme.BgInput;
            _txtNotes.ForeColor = Theme.Muted;
            _txtNotes.BorderStyle = BorderStyle.FixedSingle;
            _txtNotes.Font = new Font("Consolas", 8.5f);
            _txtNotes.SetBounds(14, 40, 500, 112);
            _txtNotes.Text = "Save files are stored safely in:\r\n  " + UpdateEngine.GetSavesDir() +
                "\r\n\r\nUpdating never touches or deletes your save files.";
            card.Controls.Add(_txtNotes);

            _progress = new AmberProgressBar();
            _progress.SetBounds(14, 162, 500, 22);
            _progress.Value = 0;
            _progress.OverlayText = "IDLE";
            card.Controls.Add(_progress);

            // Action Buttons Row
            _btnPlay = MakeButton("PLAY AMBER EPOCH", 18, 314, 210, 42, Theme.Amber, Theme.BgDeep, true);
            _btnPlay.Font = new Font("Segoe UI", 11f, FontStyle.Bold);
            _btnPlay.Click += delegate { LaunchGame(); };
            this.Controls.Add(_btnPlay);

            _btnUpdate = MakeButton("CHECK UPDATES", 238, 314, 146, 42, Theme.BgCard, Theme.AmberBright, true);
            _btnUpdate.Click += delegate
            {
                if (_isBusy)
                {
                    _cancelRequested = true;
                    SetStatus("Canceling update...", Theme.RedWarn);
                    return;
                }
                if (_lastInfo != null && _lastInfo.UpdateAvailable)
                {
                    StartInstallUpdateAsync(_lastInfo);
                }
                else
                {
                    StartCheckAsync(false);
                }
            };
            this.Controls.Add(_btnUpdate);

            _btnSettings = MakeButton("SETTINGS", 394, 314, 82, 42, Theme.BgCard, Theme.Ivory, false);
            _btnSettings.Click += delegate
            {
                if (_isBusy) return;
                using (SettingsDialog dlg = new SettingsDialog(_cfg, this.Icon))
                {
                    if (dlg.ShowDialog(this) == DialogResult.OK)
                    {
                        UpdateEngine.SaveConfig(_configPath, _cfg);
                        RefreshHeaderInfo();
                        StartCheckAsync(false);
                    }
                }
            };
            this.Controls.Add(_btnSettings);

            _btnSaves = MakeButton("SAVES", 484, 314, 62, 42, Theme.BgCard, Theme.Muted, false);
            _btnSaves.Click += delegate
            {
                string sd = UpdateEngine.GetSavesDir();
                Directory.CreateDirectory(sd);
                Process.Start("explorer.exe", sd);
            };
            this.Controls.Add(_btnSaves);
        }

        private Button MakeButton(string text, int x, int y, int w, int h, Color bg, Color fg, bool bold)
        {
            Button b = new Button();
            b.Text = text;
            b.SetBounds(x, y, w, h);
            b.FlatStyle = FlatStyle.Flat;
            b.FlatAppearance.BorderColor = Theme.Bronze;
            b.FlatAppearance.BorderSize = 1;
            b.BackColor = bg;
            b.ForeColor = fg;
            b.Font = new Font("Segoe UI", 9f, bold ? FontStyle.Bold : FontStyle.Regular);
            b.Cursor = Cursors.Hand;
            return b;
        }

        private void RefreshHeaderInfo()
        {
            string ver = UpdateEngine.ReadLocalVersion(_appDir);
            _lblVersion.Text = "INSTALLED: " + ver;
            string mode = (_cfg.source_mode ?? "auto").ToUpperInvariant();
            string srcDesc = "SOURCE: " + mode;
            if (mode == "FOLDER" && !string.IsNullOrEmpty(_cfg.update_folder))
                srcDesc = "SOURCE: SHARED FOLDER";
            else if (mode == "GITHUB")
                srcDesc = "SOURCE: GITHUB RELEASES";
            else if (mode == "AUTO" && !string.IsNullOrEmpty(_cfg.update_folder))
                srcDesc = "SOURCE: FOLDER + GITHUB";
            _lblSource.Text = srcDesc;
        }

        private void SetStatus(string text, Color color)
        {
            if (this.InvokeRequired)
            {
                try { this.BeginInvoke((Action)delegate { SetStatus(text, color); }); } catch { }
                return;
            }
            _lblStatus.Text = text;
            _lblStatus.ForeColor = color;
        }

        private void SetProgress(int pct, string overlay)
        {
            if (this.InvokeRequired)
            {
                try { this.BeginInvoke((Action)delegate { SetProgress(pct, overlay); }); } catch { }
                return;
            }
            _progress.Value = Math.Max(0, Math.Min(100, pct));
            _progress.OverlayText = overlay;
        }

        private void SetUiBusy(bool busy, string updateBtnText)
        {
            if (this.InvokeRequired)
            {
                try { this.BeginInvoke((Action)delegate { SetUiBusy(busy, updateBtnText); }); } catch { }
                return;
            }
            _isBusy = busy;
            _btnPlay.Enabled = !busy;
            _btnSettings.Enabled = !busy;
            _btnUpdate.Text = updateBtnText;
        }

        private void StartCheckAsync(bool allowAutoInstall)
        {
            if (_isBusy) return;
            _cancelRequested = false;
            SetUiBusy(true, "CHECKING...");
            SetStatus("Checking for updates (" + (_cfg.source_mode ?? "auto").ToUpperInvariant() + ")...", Theme.CyanAccent);
            SetProgress(15, "CONNECTING...");

            ThreadPool.QueueUserWorkItem(delegate
            {
                UpdateInfo info = UpdateEngine.CheckForUpdates(_cfg, _appDir);
                _lastInfo = info;

                try
                {
                    this.BeginInvoke((Action)delegate
                    {
                        if (!string.IsNullOrEmpty(info.ErrorMessage))
                        {
                            SetUiBusy(false, "RETRY CHECK");
                            SetStatus("Offline / Update Check Notice — installed game is still ready to play.", Theme.Amber);
                            SetProgress(0, "OFFLINE / READY");
                            _txtNotes.Text = info.ErrorMessage +
                                "\r\n\r\nYou can still click PLAY AMBER EPOCH to play " + info.LocalVersion +
                                ", or open SETTINGS to point at a Shared Folder, Direct URL, or GitHub Token.";
                            return;
                        }

                        if (info.UpdateAvailable)
                        {
                            string sz = info.FileSize > 0 ? (" (" + UpdateEngine.FormatBytes(info.FileSize) + ")") : "";
                            _txtNotes.Text = "NEW VERSION FOUND: " + info.RemoteVersion + " via " + info.SourceLabel + sz +
                                "\r\n\r\n" + (info.Notes ?? "");
                            if (allowAutoInstall && _cfg.auto_download_and_install)
                            {
                                SetUiBusy(false, "UPDATE NOW");
                                StartInstallUpdateAsync(info);
                            }
                            else
                            {
                                SetUiBusy(false, "UPDATE TO " + info.RemoteVersion);
                                SetStatus("Update available: " + info.LocalVersion + " -> " + info.RemoteVersion, Theme.AmberBright);
                                SetProgress(0, "UPDATE AVAILABLE");
                            }
                        }
                        else
                        {
                            SetUiBusy(false, "CHECK UPDATES");
                            SetStatus("Amber Epoch is up to date! (" + info.LocalVersion + " via " + info.SourceLabel + ")", Theme.GreenOk);
                            SetProgress(100, "UP TO DATE (" + info.LocalVersion + ")");
                            _txtNotes.Text = "You are running the latest version (" + info.LocalVersion + ").\r\n" +
                                "Checked: " + info.SourceLabel + "\r\n\r\n" +
                                "Saves folder:\r\n  " + UpdateEngine.GetSavesDir();
                        }
                    });
                }
                catch { }
            });
        }

        private void StartInstallUpdateAsync(UpdateInfo info)
        {
            if (_isBusy) return;
            _cancelRequested = false;
            SetUiBusy(true, "CANCEL");
            SetStatus("Downloading & installing " + info.RemoteVersion + "...", Theme.AmberBright);
            SetProgress(5, "STARTING UPDATE...");

            ThreadPool.QueueUserWorkItem(delegate
            {
                try
                {
                    UpdateEngine.ApplyUpdate(
                        info,
                        _cfg,
                        _appDir,
                        delegate(int pct, string msg) { SetProgress(pct, msg); },
                        delegate { return _cancelRequested; }
                    );

                    this.BeginInvoke((Action)delegate
                    {
                        _lastInfo.UpdateAvailable = false;
                        RefreshHeaderInfo();
                        SetUiBusy(false, "CHECK UPDATES");
                        SetStatus("Updated successfully to " + UpdateEngine.ReadLocalVersion(_appDir) + "!", Theme.GreenOk);
                        SetProgress(100, "READY TO PLAY");
                        if (_cfg.auto_launch_after_update)
                        {
                            LaunchGame();
                        }
                    });
                }
                catch (OperationCanceledException)
                {
                    this.BeginInvoke((Action)delegate
                    {
                        SetUiBusy(false, "UPDATE NOW");
                        SetStatus("Update canceled. You can still play your installed version.", Theme.Amber);
                        SetProgress(0, "CANCELED");
                    });
                }
                catch (Exception ex)
                {
                    this.BeginInvoke((Action)delegate
                    {
                        SetUiBusy(false, "RETRY UPDATE");
                        SetStatus("Update failed (existing game preserved safely).", Theme.RedWarn);
                        SetProgress(0, "ERROR");
                        _txtNotes.Text = "Update Error:\r\n" + ex.Message +
                            "\r\n\r\nYour installed AmberEpoch.exe and save files were NOT modified.";
                    });
                }
            });
        }

        private void LaunchGame()
        {
            string exePath = Path.Combine(_appDir, "AmberEpoch.exe");
            if (!File.Exists(exePath))
            {
                MessageBox.Show(this, "AmberEpoch.exe was not found in:\n" + _appDir + "\n\nClick CHECK UPDATES to download it.",
                    "Amber Epoch", MessageBoxButtons.OK, MessageBoxIcon.Warning);
                return;
            }
            try
            {
                ProcessStartInfo psi = new ProcessStartInfo(exePath);
                psi.WorkingDirectory = _appDir;
                Process.Start(psi);
                this.Close();
            }
            catch (Exception ex)
            {
                MessageBox.Show(this, "Failed to launch AmberEpoch.exe:\n" + ex.Message,
                    "Amber Epoch", MessageBoxButtons.OK, MessageBoxIcon.Error);
            }
        }
    }

    static class Program
    {
        [STAThread]
        static int Main(string[] args)
        {
            string appDir = UpdateEngine.GetAppDir();
            string configPath = Path.Combine(appDir, "updater_config.json");
            bool checkOnly = false;
            bool updateNow = false;
            string logPath = "";

            for (int i = 0; i < args.Length; i++)
            {
                string a = args[i];
                if (a.Equals("--check-only", StringComparison.OrdinalIgnoreCase)) checkOnly = true;
                else if (a.Equals("--update-now", StringComparison.OrdinalIgnoreCase)) updateNow = true;
                else if (a.Equals("--config", StringComparison.OrdinalIgnoreCase) && i + 1 < args.Length) configPath = args[++i];
                else if (a.Equals("--log", StringComparison.OrdinalIgnoreCase) && i + 1 < args.Length) logPath = args[++i];
            }

            if (checkOnly || updateNow)
            {
                return RunHeadless(appDir, configPath, updateNow, logPath);
            }

            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            Application.Run(new LauncherForm(appDir, configPath));
            return 0;
        }

        static int RunHeadless(string appDir, string configPath, bool applyUpdate, string logPath)
        {
            StringBuilder log = new StringBuilder();
            try
            {
                UpdaterConfig cfg = UpdateEngine.LoadConfig(configPath);
                UpdateInfo info = UpdateEngine.CheckForUpdates(cfg, appDir);
                log.AppendLine("LOCAL=" + info.LocalVersion);
                log.AppendLine("REMOTE=" + info.RemoteVersion);
                log.AppendLine("SOURCE=" + info.SourceKind + " (" + info.SourceLabel + ")");
                log.AppendLine("AVAILABLE=" + (info.UpdateAvailable ? "true" : "false"));
                if (!string.IsNullOrEmpty(info.ErrorMessage))
                {
                    log.AppendLine("ERROR=" + info.ErrorMessage);
                    WriteLog(logPath, log.ToString());
                    return 1;
                }
                if (applyUpdate && info.UpdateAvailable)
                {
                    UpdateEngine.ApplyUpdate(info, cfg, appDir,
                        delegate(int pct, string msg) { log.AppendLine("[" + pct + "%] " + msg); },
                        delegate { return false; });
                    log.AppendLine("UPDATED_TO=" + UpdateEngine.ReadLocalVersion(appDir));
                    log.AppendLine("RESULT=UPDATED");
                    WriteLog(logPath, log.ToString());
                    return 0;
                }
                log.AppendLine("RESULT=" + (info.UpdateAvailable ? "UPDATE_AVAILABLE" : "UP_TO_DATE"));
                WriteLog(logPath, log.ToString());
                return info.UpdateAvailable ? 10 : 0;
            }
            catch (Exception ex)
            {
                log.AppendLine("ERROR=" + ex.Message);
                WriteLog(logPath, log.ToString());
                return 2;
            }
        }

        static void WriteLog(string logPath, string content)
        {
            Console.Write(content);
            if (!string.IsNullOrEmpty(logPath))
            {
                try { File.WriteAllText(logPath, content, Encoding.UTF8); } catch { }
            }
        }
    }
}
