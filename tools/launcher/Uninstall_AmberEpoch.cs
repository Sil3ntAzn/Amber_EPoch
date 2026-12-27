using System;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Windows.Forms;
using Microsoft.Win32;

namespace AmberEpochUninstaller
{
    static class Uninstaller
    {
        public static string GetSavesDir()
        {
            return Path.Combine(
                Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData),
                "Godot", "app_userdata", "Amber Epoch");
        }

        public static void RunUninstall(string installDir, bool deleteSaves)
        {
            // Remove Desktop shortcut
            try
            {
                string deskLnk = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory), "Amber Epoch.lnk");
                if (File.Exists(deskLnk)) File.Delete(deskLnk);
            }
            catch { }

            // Remove Start Menu folder
            try
            {
                string smDir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Programs), "Amber Epoch");
                if (Directory.Exists(smDir)) Directory.Delete(smDir, true);
            }
            catch { }

            // Remove HKCU Uninstall registry key
            try
            {
                Registry.CurrentUser.DeleteSubKeyTree(@"Software\Microsoft\Windows\CurrentVersion\Uninstall\AmberEpoch", false);
            }
            catch { }

            // Delete game files inside installDir (except running uninstaller itself)
            string[] toRemove = new string[] {
                "AmberEpoch.exe", "AmberEpoch.exe.bak", "ported_dex_sprites.pak", "ported_dex_sprites.pak.tmp",
                "AmberEpochLauncher.exe", "AmberEpochLauncher.exe.new", "Install_AmberEpoch.exe",
                "app_icon.ico", "version.txt", "updater_config.json", "README.txt"
            };
            for (int i = 0; i < toRemove.Length; i++)
            {
                string p = Path.Combine(installDir, toRemove[i]);
                try { if (File.Exists(p)) File.Delete(p); } catch { }
            }
            string staging = Path.Combine(installDir, "_update_staging");
            try { if (Directory.Exists(staging)) Directory.Delete(staging, true); } catch { }

            if (deleteSaves)
            {
                try
                {
                    string sd = GetSavesDir();
                    if (Directory.Exists(sd)) Directory.Delete(sd, true);
                }
                catch { }
            }

            // Schedule self-deletion of Uninstall_AmberEpoch.exe and installDir if empty
            try
            {
                string selfExe = Application.ExecutablePath;
                string cmd = "/c ping 127.0.0.1 -n 2 >nul & del /f /q \"" + selfExe + "\" >nul 2>&1 & rmdir \"" + installDir + "\" >nul 2>&1";
                ProcessStartInfo psi = new ProcessStartInfo("cmd.exe", cmd);
                psi.WindowStyle = ProcessWindowStyle.Hidden;
                psi.CreateNoWindow = true;
                psi.UseShellExecute = false;
                Process.Start(psi);
            }
            catch { }
        }
    }

    public class UninstallForm : Form
    {
        private CheckBox _chkSaves;
        private string _installDir;

        public UninstallForm(string installDir)
        {
            _installDir = installDir;
            this.Text = "Uninstall Amber Epoch";
            this.Size = new Size(460, 235);
            this.FormBorderStyle = FormBorderStyle.FixedDialog;
            this.MaximizeBox = false;
            this.MinimizeBox = false;
            this.StartPosition = FormStartPosition.CenterScreen;
            this.BackColor = Color.FromArgb(20, 21, 26);
            this.ForeColor = Color.FromArgb(242, 234, 211);
            this.Font = new Font("Segoe UI", 9.5f);

            string ico = Path.Combine(_installDir, "app_icon.ico");
            if (File.Exists(ico))
            {
                try { this.Icon = new Icon(ico); } catch { }
            }

            Label title = new Label();
            title.Text = "Uninstall Amber Epoch?";
            title.Font = new Font("Segoe UI", 13f, FontStyle.Bold);
            title.ForeColor = Color.FromArgb(255, 226, 138);
            title.SetBounds(18, 16, 410, 26);
            this.Controls.Add(title);

            Label info = new Label();
            info.Text = "This will remove Amber Epoch from:\n" + _installDir + "\nYour save files will be KEPT safe unless you check the box below.";
            info.ForeColor = Color.FromArgb(182, 174, 156);
            info.SetBounds(18, 48, 414, 54);
            this.Controls.Add(info);

            _chkSaves = new CheckBox();
            _chkSaves.Text = "Also permanently delete my save files (AppData\\...\\Amber Epoch)";
            _chkSaves.ForeColor = Color.FromArgb(240, 128, 110);
            _chkSaves.Checked = false;
            _chkSaves.SetBounds(18, 110, 414, 24);
            this.Controls.Add(_chkSaves);

            Button btnCancel = new Button();
            btnCancel.Text = "Cancel";
            btnCancel.FlatStyle = FlatStyle.Flat;
            btnCancel.FlatAppearance.BorderColor = Color.FromArgb(140, 98, 57);
            btnCancel.BackColor = Color.FromArgb(29, 31, 39);
            btnCancel.ForeColor = Color.FromArgb(242, 234, 211);
            btnCancel.SetBounds(244, 150, 86, 32);
            btnCancel.Click += delegate { this.Close(); };
            this.Controls.Add(btnCancel);

            Button btnUninstall = new Button();
            btnUninstall.Text = "Uninstall";
            btnUninstall.FlatStyle = FlatStyle.Flat;
            btnUninstall.FlatAppearance.BorderColor = Color.FromArgb(180, 74, 62);
            btnUninstall.BackColor = Color.FromArgb(196, 68, 56);
            btnUninstall.ForeColor = Color.White;
            btnUninstall.Font = new Font("Segoe UI", 9.5f, FontStyle.Bold);
            btnUninstall.SetBounds(338, 150, 94, 32);
            btnUninstall.Click += delegate
            {
                Uninstaller.RunUninstall(_installDir, _chkSaves.Checked);
                MessageBox.Show(this, "Amber Epoch has been uninstalled.", "Amber Epoch", MessageBoxButtons.OK, MessageBoxIcon.Information);
                this.Close();
            };
            this.Controls.Add(btnUninstall);
            this.CancelButton = btnCancel;
        }
    }

    static class Program
    {
        [STAThread]
        static int Main(string[] args)
        {
            string dir = AppDomain.CurrentDomain.BaseDirectory.TrimEnd('\\', '/');
            bool silent = false;
            bool deleteSaves = false;
            for (int i = 0; i < args.Length; i++)
            {
                if (args[i].Equals("--silent", StringComparison.OrdinalIgnoreCase)) silent = true;
                else if (args[i].Equals("--delete-saves", StringComparison.OrdinalIgnoreCase)) deleteSaves = true;
            }
            if (silent)
            {
                Uninstaller.RunUninstall(dir, deleteSaves);
                return 0;
            }
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            Application.Run(new UninstallForm(dir));
            return 0;
        }
    }
}
