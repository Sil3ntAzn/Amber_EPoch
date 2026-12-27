using System;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.IO;
using System.Reflection;
using System.Text;
using System.Threading;
using System.Web.Script.Serialization;
using System.Windows.Forms;
using Microsoft.Win32;

namespace AmberEpochInstaller
{
    public static class Theme
    {
        public static readonly Color BgDeep      = Color.FromArgb(20, 21, 26);
        public static readonly Color BgCard      = Color.FromArgb(29, 31, 39);
        public static readonly Color BgInput     = Color.FromArgb(16, 17, 22);
        public static readonly Color Bronze      = Color.FromArgb(140, 98, 57);
        public static readonly Color Amber       = Color.FromArgb(244, 162, 54);
        public static readonly Color AmberBright = Color.FromArgb(255, 226, 138);
        public static readonly Color Ivory       = Color.FromArgb(242, 234, 211);
        public static readonly Color Muted       = Color.FromArgb(172, 164, 146);
        public static readonly Color GreenOk     = Color.FromArgb(98, 224, 138);
    }

    public class InstallerEngine
    {
        public static string ReadSourceVersion(string srcDir)
        {
            string vf = Path.Combine(srcDir, "version.txt");
            if (File.Exists(vf))
            {
                try { return File.ReadAllText(vf, Encoding.UTF8).Trim(); }
                catch { }
            }
            return "v1.8.25";
        }

        public static string DefaultInstallDir()
        {
            return Path.Combine(
                Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                "AmberEpoch");
        }

        public static void CreateShortcut(string shortcutPath, string targetPath, string workingDir, string iconPath, string description)
        {
            Type shellType = Type.GetTypeFromProgID("WScript.Shell");
            if (shellType == null) return;
            object shell = Activator.CreateInstance(shellType);
            object sc = shellType.InvokeMember("CreateShortcut", BindingFlags.InvokeMethod, null, shell, new object[] { shortcutPath });
            Type scType = sc.GetType();
            scType.InvokeMember("TargetPath", BindingFlags.SetProperty, null, sc, new object[] { targetPath });
            scType.InvokeMember("WorkingDirectory", BindingFlags.SetProperty, null, sc, new object[] { workingDir });
            scType.InvokeMember("Description", BindingFlags.SetProperty, null, sc, new object[] { description });
            if (!string.IsNullOrEmpty(iconPath) && File.Exists(iconPath))
            {
                scType.InvokeMember("IconLocation", BindingFlags.SetProperty, null, sc, new object[] { iconPath + ",0" });
            }
            scType.InvokeMember("Save", BindingFlags.InvokeMethod, null, sc, null);
        }

        public static void RegisterUninstaller(string installDir, string version)
        {
            try
            {
                string keyPath = @"Software\Microsoft\Windows\CurrentVersion\Uninstall\AmberEpoch";
                using (RegistryKey key = Registry.CurrentUser.CreateSubKey(keyPath))
                {
                    if (key == null) return;
                    key.SetValue("DisplayName", "Amber Epoch");
                    key.SetValue("DisplayVersion", version);
                    key.SetValue("Publisher", "Amber Epoch Studio");
                    key.SetValue("InstallLocation", installDir);
                    string ico = Path.Combine(installDir, "app_icon.ico");
                    if (File.Exists(ico)) key.SetValue("DisplayIcon", ico);
                    string uninst = Path.Combine(installDir, "Uninstall_AmberEpoch.exe");
                    if (File.Exists(uninst)) key.SetValue("UninstallString", "\"" + uninst + "\"");
                    key.SetValue("NoModify", 1, RegistryValueKind.DWord);
                    key.SetValue("NoRepair", 1, RegistryValueKind.DWord);
                }
            }
            catch { }
        }

        public static void PerformInstall(
            string srcDir,
            string targetDir,
            string customUpdateFolder,
            bool desktopShortcut,
            bool startMenuShortcut,
            Action<int, string> onProgress)
        {
            string srcExe = Path.Combine(srcDir, "AmberEpoch.exe");
            if (!File.Exists(srcExe))
                throw new FileNotFoundException("AmberEpoch.exe was not found next to the installer! Please extract the entire ZIP first.");

            // Check if AmberEpoch is running in target dir
            Process[] running = Process.GetProcessesByName("AmberEpoch");
            if (running != null && running.Length > 0)
                throw new InvalidOperationException("AmberEpoch.exe is currently running. Please close the game and click Install again.");

            Directory.CreateDirectory(targetDir);

            string[] files = new string[] {
                "AmberEpoch.exe",
                "ported_dex_sprites.pak",
                "AmberEpochLauncher.exe",
                "Uninstall_AmberEpoch.exe",
                "app_icon.ico",
                "version.txt",
                "README.txt"
            };

            long totalBytes = 0;
            for (int i = 0; i < files.Length; i++)
            {
                string p = Path.Combine(srcDir, files[i]);
                if (File.Exists(p)) totalBytes += new FileInfo(p).Length;
            }
            if (totalBytes <= 0) totalBytes = 1;

            long copiedBytes = 0;
            byte[] buf = new byte[65536];

            for (int i = 0; i < files.Length; i++)
            {
                string srcFile = Path.Combine(srcDir, files[i]);
                if (!File.Exists(srcFile)) continue;
                string dstFile = Path.Combine(targetDir, files[i]);

                // Skip copy if installer is being run from inside targetDir already
                if (string.Equals(Path.GetFullPath(srcFile), Path.GetFullPath(dstFile), StringComparison.OrdinalIgnoreCase))
                {
                    copiedBytes += new FileInfo(srcFile).Length;
                    continue;
                }

                if (onProgress != null) onProgress((int)Math.Min(88, (copiedBytes * 88) / totalBytes), "Installing " + files[i] + "...");
                using (FileStream input = File.OpenRead(srcFile))
                using (FileStream output = File.Create(dstFile))
                {
                    int read;
                    DateTime lastUi = DateTime.MinValue;
                    while ((read = input.Read(buf, 0, buf.Length)) > 0)
                    {
                        output.Write(buf, 0, read);
                        copiedBytes += read;
                        if (onProgress != null && (DateTime.UtcNow - lastUi).TotalMilliseconds > 80)
                        {
                            lastUi = DateTime.UtcNow;
                            int pct = (int)Math.Min(88, (copiedBytes * 88) / totalBytes);
                            onProgress(pct, "Installing " + files[i] + " (" + pct + "%)...");
                        }
                    }
                }
            }

            // Optional sidecar Infinite Fusion 242k custom sprite library (ported_dex/) if shipped beside installer
            string srcSidecar = Path.Combine(srcDir, "ported_dex");
            string dstSidecar = Path.Combine(targetDir, "ported_dex");
            if (Directory.Exists(srcSidecar) &&
                !string.Equals(Path.GetFullPath(srcSidecar), Path.GetFullPath(dstSidecar), StringComparison.OrdinalIgnoreCase))
            {
                if (onProgress != null) onProgress(89, "Installing optional Infinite Fusion sprite sidecar pack...");
                CopyDirectoryRecursive(srcSidecar, dstSidecar, onProgress);
            }

            // Write or preserve updater_config.json
            if (onProgress != null) onProgress(92, "Configuring Auto-Updater...");
            string srcCfg = Path.Combine(srcDir, "updater_config.json");
            string dstCfg = Path.Combine(targetDir, "updater_config.json");
            if (!File.Exists(dstCfg) && File.Exists(srcCfg))
            {
                File.Copy(srcCfg, dstCfg, false);
            }
            if (!string.IsNullOrEmpty(customUpdateFolder))
            {
                try
                {
                    JavaScriptSerializer js = new JavaScriptSerializer();
                    System.Collections.Generic.Dictionary<string, object> dict =
                        File.Exists(dstCfg)
                        ? js.Deserialize<System.Collections.Generic.Dictionary<string, object>>(File.ReadAllText(dstCfg, Encoding.UTF8))
                        : new System.Collections.Generic.Dictionary<string, object>();
                    dict["update_folder"] = customUpdateFolder.Trim();
                    if (!dict.ContainsKey("source_mode")) dict["source_mode"] = "auto";
                    if (!dict.ContainsKey("github_repo")) dict["github_repo"] = "Sil3ntAzn/Amber_EPoch";
                    if (!dict.ContainsKey("auto_check_on_launch")) dict["auto_check_on_launch"] = true;
                    if (!dict.ContainsKey("auto_download_and_install")) dict["auto_download_and_install"] = true;
                    File.WriteAllText(dstCfg, js.Serialize(dict), Encoding.UTF8);
                }
                catch { }
            }

            string launcherExe = Path.Combine(targetDir, "AmberEpochLauncher.exe");
            string iconFile    = Path.Combine(targetDir, "app_icon.ico");
            string targetExe   = File.Exists(launcherExe) ? launcherExe : Path.Combine(targetDir, "AmberEpoch.exe");

            if (desktopShortcut)
            {
                if (onProgress != null) onProgress(95, "Creating Desktop shortcut...");
                string desk = Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory);
                CreateShortcut(Path.Combine(desk, "Amber Epoch.lnk"), targetExe, targetDir, iconFile, "Play & Auto-Update Amber Epoch");
            }

            if (startMenuShortcut)
            {
                if (onProgress != null) onProgress(97, "Creating Start Menu shortcuts...");
                string startMenuDir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Programs), "Amber Epoch");
                Directory.CreateDirectory(startMenuDir);
                CreateShortcut(Path.Combine(startMenuDir, "Amber Epoch.lnk"), targetExe, targetDir, iconFile, "Play & Auto-Update Amber Epoch");
                string uninst = Path.Combine(targetDir, "Uninstall_AmberEpoch.exe");
                if (File.Exists(uninst))
                {
                    CreateShortcut(Path.Combine(startMenuDir, "Uninstall Amber Epoch.lnk"), uninst, targetDir, iconFile, "Uninstall Amber Epoch");
                }
            }

            if (onProgress != null) onProgress(99, "Registering Windows App entry...");
            RegisterUninstaller(targetDir, ReadSourceVersion(srcDir));

            if (onProgress != null) onProgress(100, "Installation complete!");
        }

        private static void CopyDirectoryRecursive(string srcRoot, string dstRoot, Action<int, string> onProgress)
        {
            Directory.CreateDirectory(dstRoot);
            string[] allDirs = Directory.GetDirectories(srcRoot, "*", SearchOption.AllDirectories);
            for (int i = 0; i < allDirs.Length; i++)
            {
                string rel = allDirs[i].Substring(srcRoot.Length).TrimStart('\\', '/');
                Directory.CreateDirectory(Path.Combine(dstRoot, rel));
            }
            string[] allFiles = Directory.GetFiles(srcRoot, "*", SearchOption.AllDirectories);
            DateTime lastUi = DateTime.MinValue;
            for (int i = 0; i < allFiles.Length; i++)
            {
                string sf = allFiles[i];
                string rel = sf.Substring(srcRoot.Length).TrimStart('\\', '/');
                string df = Path.Combine(dstRoot, rel);
                File.Copy(sf, df, true);
                if (onProgress != null && (DateTime.UtcNow - lastUi).TotalMilliseconds > 150)
                {
                    lastUi = DateTime.UtcNow;
                    int pct = 89 + (int)Math.Min(3, ((long)i * 3) / Math.Max(1, allFiles.Length));
                    onProgress(pct, "Installing sidecar sprites (" + (i + 1) + " / " + allFiles.Length + ")...");
                }
            }
        }
    }

    public class InstallerForm : Form
    {
        private string _srcDir;
        private string _version;
        private TextBox _txtInstallDir;
        private TextBox _txtUpdateFolder;
        private CheckBox _chkDesktop;
        private CheckBox _chkStartMenu;
        private CheckBox _chkLaunch;
        private ProgressBar _progress;
        private Label _lblStatus;
        private Button _btnInstall;
        private Button _btnCancel;

        public InstallerForm(string srcDir)
        {
            _srcDir = srcDir;
            _version = InstallerEngine.ReadSourceVersion(srcDir);

            this.Text = "Install Amber Epoch (" + _version + ")";
            this.Size = new Size(560, 405);
            this.FormBorderStyle = FormBorderStyle.FixedSingle;
            this.MaximizeBox = false;
            this.StartPosition = FormStartPosition.CenterScreen;
            this.BackColor = Theme.BgDeep;
            this.ForeColor = Theme.Ivory;
            this.Font = new Font("Segoe UI", 9f);

            string icoPath = Path.Combine(_srcDir, "app_icon.ico");
            if (File.Exists(icoPath))
            {
                try { this.Icon = new Icon(icoPath); } catch { }
            }

            BuildUi();
        }

        private void BuildUi()
        {
            Panel hdr = new Panel();
            hdr.BackColor = Theme.BgCard;
            hdr.SetBounds(0, 0, 560, 74);
            hdr.Paint += delegate(object s, PaintEventArgs e)
            {
                using (Pen p = new Pen(Theme.Bronze, 2))
                    e.Graphics.DrawLine(p, 0, hdr.Height - 1, hdr.Width, hdr.Height - 1);
            };
            this.Controls.Add(hdr);

            PictureBox pic = new PictureBox();
            pic.SetBounds(16, 12, 48, 48);
            pic.SizeMode = PictureBoxSizeMode.Zoom;
            if (this.Icon != null) pic.Image = this.Icon.ToBitmap();
            hdr.Controls.Add(pic);

            Label title = new Label();
            title.Text = "AMBER EPOCH SETUP  •  " + _version;
            title.Font = new Font("Segoe UI", 13.5f, FontStyle.Bold);
            title.ForeColor = Theme.AmberBright;
            title.SetBounds(76, 13, 450, 26);
            hdr.Controls.Add(title);

            Label sub = new Label();
            sub.Text = "Installs Amber Epoch + Auto-Updater Launcher (No Admin required, Saves preserved)";
            sub.ForeColor = Theme.Muted;
            sub.Font = new Font("Segoe UI", 8.5f);
            sub.SetBounds(78, 42, 460, 18);
            hdr.Controls.Add(sub);

            int y = 88;
            AddLabel("Install Location:", 18, y, 220, true);
            _txtInstallDir = AddTextBox(InstallerEngine.DefaultInstallDir(), 18, y + 20, 418);
            Button btnBrowseDir = MakeBtn("Browse...", 442, y + 19, 86, 24, Theme.BgCard, Theme.Ivory, false);
            btnBrowseDir.Click += delegate
            {
                using (FolderBrowserDialog fbd = new FolderBrowserDialog())
                {
                    fbd.Description = "Choose where to install Amber Epoch";
                    if (fbd.ShowDialog(this) == DialogResult.OK)
                    {
                        string p = fbd.SelectedPath;
                        if (!p.EndsWith("AmberEpoch", StringComparison.OrdinalIgnoreCase))
                            p = Path.Combine(p, "AmberEpoch");
                        _txtInstallDir.Text = p;
                    }
                }
            };
            this.Controls.Add(btnBrowseDir);
            y += 54;

            AddLabel("Optional Shared Update Folder (Google Drive / OneDrive / LAN — leave blank for GitHub):", 18, y, 515, true);
            _txtUpdateFolder = AddTextBox("", 18, y + 20, 418);
            Button btnBrowseUpd = MakeBtn("Browse...", 442, y + 19, 86, 24, Theme.BgCard, Theme.Ivory, false);
            btnBrowseUpd.Click += delegate
            {
                using (FolderBrowserDialog fbd = new FolderBrowserDialog())
                {
                    fbd.Description = "Optional: pick a shared update folder (Google Drive, OneDrive, Dropbox, USB, or LAN)";
                    if (fbd.ShowDialog(this) == DialogResult.OK)
                    {
                        _txtUpdateFolder.Text = fbd.SelectedPath;
                    }
                }
            };
            this.Controls.Add(btnBrowseUpd);
            y += 54;

            _chkDesktop = AddCheck("Create Desktop shortcut (\"Amber Epoch\")", true, 18, y);
            y += 24;
            _chkStartMenu = AddCheck("Create Start Menu shortcuts (Play & Uninstall)", true, 18, y);
            y += 24;
            _chkLaunch = AddCheck("Launch Amber Epoch Launcher after installation", true, 18, y);
            y += 32;

            _lblStatus = new Label();
            long payloadMb = 420;
            try
            {
                string exeF = Path.Combine(_srcDir, "AmberEpoch.exe");
                if (File.Exists(exeF)) payloadMb = Math.Max(1, new FileInfo(exeF).Length / (1024 * 1024));
            }
            catch { }
            _lblStatus.Text = "Ready to install Amber Epoch " + _version + " (~" + payloadMb + " MB).";
            _lblStatus.ForeColor = Theme.Muted;
            _lblStatus.SetBounds(18, y, 510, 18);
            this.Controls.Add(_lblStatus);
            y += 22;

            _progress = new ProgressBar();
            _progress.SetBounds(18, y, 510, 18);
            _progress.Style = ProgressBarStyle.Continuous;
            this.Controls.Add(_progress);
            y += 28;

            _btnCancel = MakeBtn("Close", 322, y, 88, 34, Theme.BgCard, Theme.Ivory, false);
            _btnCancel.Click += delegate { this.Close(); };
            this.Controls.Add(_btnCancel);

            _btnInstall = MakeBtn("INSTALL NOW", 418, y, 110, 34, Theme.Amber, Theme.BgDeep, true);
            _btnInstall.Click += delegate { BeginInstall(); };
            this.Controls.Add(_btnInstall);
            this.AcceptButton = _btnInstall;
        }

        private void BeginInstall()
        {
            string target = _txtInstallDir.Text.Trim();
            if (string.IsNullOrEmpty(target))
            {
                MessageBox.Show(this, "Please select an install folder.", "Amber Epoch Setup", MessageBoxButtons.OK, MessageBoxIcon.Warning);
                return;
            }
            string updFolder = _txtUpdateFolder.Text.Trim();
            bool desk = _chkDesktop.Checked;
            bool sm = _chkStartMenu.Checked;
            bool launch = _chkLaunch.Checked;

            _btnInstall.Enabled = false;
            _btnCancel.Enabled = false;
            _txtInstallDir.Enabled = false;
            _txtUpdateFolder.Enabled = false;

            ThreadPool.QueueUserWorkItem(delegate
            {
                try
                {
                    InstallerEngine.PerformInstall(_srcDir, target, updFolder, desk, sm,
                        delegate(int pct, string msg)
                        {
                            this.BeginInvoke((Action)delegate
                            {
                                _progress.Value = Math.Max(0, Math.Min(100, pct));
                                _lblStatus.Text = msg;
                                _lblStatus.ForeColor = Theme.AmberBright;
                            });
                        });

                    this.BeginInvoke((Action)delegate
                    {
                        _progress.Value = 100;
                        _lblStatus.Text = "Amber Epoch " + _version + " installed cleanly to " + target;
                        _lblStatus.ForeColor = Theme.GreenOk;
                        if (launch)
                        {
                            string lExe = Path.Combine(target, "AmberEpochLauncher.exe");
                            if (File.Exists(lExe))
                            {
                                ProcessStartInfo psi = new ProcessStartInfo(lExe);
                                psi.WorkingDirectory = target;
                                Process.Start(psi);
                            }
                            this.Close();
                        }
                        else
                        {
                            MessageBox.Show(this, "Amber Epoch " + _version + " has been installed!\n\nFolder: " + target,
                                "Installation Complete", MessageBoxButtons.OK, MessageBoxIcon.Information);
                            this.Close();
                        }
                    });
                }
                catch (Exception ex)
                {
                    this.BeginInvoke((Action)delegate
                    {
                        _btnInstall.Enabled = true;
                        _btnCancel.Enabled = true;
                        _txtInstallDir.Enabled = true;
                        _txtUpdateFolder.Enabled = true;
                        _lblStatus.Text = "Install failed: " + ex.Message;
                        _lblStatus.ForeColor = Color.FromArgb(240, 108, 90);
                        MessageBox.Show(this, "Installation failed:\n" + ex.Message, "Amber Epoch Setup", MessageBoxButtons.OK, MessageBoxIcon.Error);
                    });
                }
            });
        }

        private void AddLabel(string text, int x, int y, int w, bool bold)
        {
            Label l = new Label();
            l.Text = text;
            l.ForeColor = bold ? Theme.AmberBright : Theme.Ivory;
            l.Font = new Font("Segoe UI", 8.5f, bold ? FontStyle.Bold : FontStyle.Regular);
            l.SetBounds(x, y, w, 18);
            this.Controls.Add(l);
        }

        private TextBox AddTextBox(string val, int x, int y, int w)
        {
            TextBox tb = new TextBox();
            tb.Text = val;
            tb.BackColor = Theme.BgInput;
            tb.ForeColor = Theme.Ivory;
            tb.BorderStyle = BorderStyle.FixedSingle;
            tb.SetBounds(x, y, w, 23);
            this.Controls.Add(tb);
            return tb;
        }

        private CheckBox AddCheck(string text, bool isChecked, int x, int y)
        {
            CheckBox cb = new CheckBox();
            cb.Text = text;
            cb.Checked = isChecked;
            cb.ForeColor = Theme.Ivory;
            cb.SetBounds(x, y, 480, 22);
            this.Controls.Add(cb);
            return cb;
        }

        private Button MakeBtn(string text, int x, int y, int w, int h, Color bg, Color fg, bool bold)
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
    }

    static class Program
    {
        [STAThread]
        static int Main(string[] args)
        {
            string srcDir = AppDomain.CurrentDomain.BaseDirectory.TrimEnd('\\', '/');
            bool silent = false;
            bool shortcuts = true;
            string targetDir = InstallerEngine.DefaultInstallDir();
            string updateFolder = "";

            for (int i = 0; i < args.Length; i++)
            {
                string a = args[i];
                if (a.Equals("--silent", StringComparison.OrdinalIgnoreCase)) silent = true;
                else if (a.Equals("--no-shortcuts", StringComparison.OrdinalIgnoreCase)) shortcuts = false;
                else if (a.Equals("--dir", StringComparison.OrdinalIgnoreCase) && i + 1 < args.Length) targetDir = args[++i];
                else if (a.Equals("--update-folder", StringComparison.OrdinalIgnoreCase) && i + 1 < args.Length) updateFolder = args[++i];
            }

            if (silent)
            {
                try
                {
                    InstallerEngine.PerformInstall(srcDir, targetDir, updateFolder, shortcuts, shortcuts, null);
                    return 0;
                }
                catch (Exception ex)
                {
                    Console.Error.WriteLine(ex.Message);
                    return 1;
                }
            }

            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            Application.Run(new InstallerForm(srcDir));
            return 0;
        }
    }
}
