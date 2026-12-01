// Lex OS launcher (LexOS.exe). Built on the user's own PC by Build-LexOS-Exe.cmd with the C# compiler that ships
// with Windows (.NET Framework 4.x), so it carries no "downloaded from the internet" mark. C# 5 syntax only.
// It only starts the Lex OS PowerShell scripts that sit next to it; it changes nothing by itself.
using System;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Reflection;
using System.Security.Principal;
using System.Windows.Forms;

[assembly: AssemblyTitle("Lex OS")]
[assembly: AssemblyDescription("Lex OS gaming toolkit for Windows 11")]
[assembly: AssemblyCompany("Lex OS")]
[assembly: AssemblyProduct("Lex OS")]
[assembly: AssemblyCopyright("Lex OS")]
[assembly: AssemblyVersion("0.5.0.0")]
[assembly: AssemblyFileVersion("0.5.0.0")]

namespace LexOS
{
    public static class Program
    {
        [STAThread]
        public static void Main()
        {
            // Lex OS needs administrator rights (the manifest asks too; this covers a build without it).
            if (!new WindowsPrincipal(WindowsIdentity.GetCurrent()).IsInRole(WindowsBuiltInRole.Administrator))
            {
                try
                {
                    ProcessStartInfo psi = new ProcessStartInfo(Application.ExecutablePath);
                    psi.Verb = "runas";
                    psi.UseShellExecute = true;
                    Process.Start(psi);
                }
                catch (Exception) { MessageBox.Show("Lex OS needs administrator rights. Click Yes on the prompt.", "Lex OS"); }
                return;
            }
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            Application.Run(new MainForm());
        }
    }

    public class MainForm : Form
    {
        static readonly Color Bg = Color.FromArgb(11, 15, 20);
        static readonly Color Panel = Color.FromArgb(22, 28, 36);
        static readonly Color Accent = Color.FromArgb(0, 229, 255);
        static readonly Color Text1 = Color.FromArgb(230, 236, 242);
        static readonly Color Text2 = Color.FromArgb(140, 152, 166);
        readonly string root;
        Label status;

        public MainForm()
        {
            root = Path.GetDirectoryName(Application.ExecutablePath);
            SuspendLayout();
            AutoScaleDimensions = new SizeF(96F, 96F);   // laid out at 100%; Windows scaling (125%, 150%...) enlarges it
            AutoScaleMode = AutoScaleMode.Dpi;
            Text = "Lex OS";
            BackColor = Bg;
            ForeColor = Text1;
            FormBorderStyle = FormBorderStyle.FixedSingle;
            MaximizeBox = false;
            StartPosition = FormStartPosition.CenterScreen;
            ClientSize = new Size(560, 640);
            Font = new Font("Segoe UI", 10f);
            try { Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath); } catch (Exception) { }

            string logoPath = Path.Combine(root, @"assets\branding\logo.png");
            int top = 20;
            if (File.Exists(logoPath))
            {
                PictureBox logo = new PictureBox();
                logo.Image = Image.FromFile(logoPath);
                logo.SizeMode = PictureBoxSizeMode.Zoom;
                logo.SetBounds(24, top, 56, 56);
                Controls.Add(logo);
            }
            Label title = new Label();
            title.Text = "LEX OS";
            title.Font = new Font("Segoe UI Semibold", 22f);
            title.ForeColor = Accent;
            title.AutoSize = true;
            title.Location = new Point(92, top);
            Controls.Add(title);
            Label sub = new Label();
            sub.Text = "Gaming toolkit for Windows 11  -  v0.5.0";
            sub.ForeColor = Text2;
            sub.AutoSize = true;
            sub.Location = new Point(96, top + 42);
            Controls.Add(sub);
            top += 92;

            if (!File.Exists(Path.Combine(root, "LexOS.ps1")))
            {
                Label err = new Label();
                err.Text = "LexOS.exe must sit in the Lex OS folder (next to LexOS.ps1).\nMove it into that folder and start it again.";
                err.ForeColor = Color.FromArgb(255, 120, 120);
                err.SetBounds(24, top, 512, 60);
                Controls.Add(err);
                ResumeLayout(false);
                return;
            }

            AddButton("One-click setup", "Report, checks, NVIDIA driver, applies Lex OS Experimental", ref top, true,
                delegate { RunScript("Setup-LexOS.ps1", "", false); });
            AddButton("Lex OS menu", "Every preset, single tweaks, Max / Overkill, undo", ref top, false,
                delegate { RunScript("LexOS.ps1", "", false); });
            AddButton("Benchmark a game (LexBench)", "Average FPS, 1% / 0.1% lows, stutter, latency", ref top, false,
                delegate { RunScript(@"bench\LexBench.ps1", "", false); });
            AddButton("LexTune", "Tests Experimental + Lab tweaks on this PC, keeps only winners", ref top, false,
                delegate { RunScript(@"bench\LexTune.ps1", "", false); });
            AddButton("Game compatibility check", "Valorant, FACEIT, Fortnite, Store, Xbox", ref top, false,
                delegate { RunScript("LexOS.ps1", "-Action Check", true); });
            AddButton("PC report", "Where your CPU, RAM, GPU and anti-cheat settings stand", ref top, false,
                delegate { RunScript(@"bench\Get-PcReport.ps1", "", true); });
            AddButton("Fix Valorant / FACEIT", "Turns their requirements back on", ref top, false,
                delegate { RunScript("LexOS.ps1", "-Action FixAntiCheat", true); });
            AddButton("Fix Microsoft Store / Xbox", "Re-enables Store, Xbox and Gaming Services", ref top, false,
                delegate { RunScript("LexOS.ps1", "-Action FixStore", true); });
            AddButton("Undo everything", "Puts back every value Lex OS changed", ref top, false,
                delegate
                {
                    if (MessageBox.Show("Undo every Lex OS change?", "Lex OS", MessageBoxButtons.YesNo, MessageBoxIcon.Question) == DialogResult.Yes)
                        RunScript("LexOS.ps1", "-Action Revert", true);
                });

            status = new Label();
            status.Text = "Valorant, FACEIT, Fortnite, CS2, Store and Xbox keep working on every preset except Max / Overkill.";
            status.ForeColor = Text2;
            status.SetBounds(24, 596, 512, 36);
            Controls.Add(status);
            ResumeLayout(false);
        }

        void AddButton(string label, string hint, ref int top, bool primary, EventHandler onClick)
        {
            Button b = new Button();
            b.Text = label;
            b.TextAlign = ContentAlignment.MiddleLeft;
            b.FlatStyle = FlatStyle.Flat;
            b.FlatAppearance.BorderSize = primary ? 0 : 1;
            b.FlatAppearance.BorderColor = Color.FromArgb(40, 48, 58);
            b.BackColor = primary ? Accent : Panel;
            b.ForeColor = primary ? Bg : Text1;
            b.Font = new Font("Segoe UI Semibold", 10.5f);
            b.SetBounds(24, top, 220, 40);
            b.Cursor = Cursors.Hand;
            b.Click += onClick;
            Controls.Add(b);
            Label h = new Label();
            h.Text = hint;
            h.ForeColor = Text2;
            h.Font = new Font("Segoe UI", 9f);
            h.SetBounds(256, top + 2, 290, 38);
            h.TextAlign = ContentAlignment.MiddleLeft;
            Controls.Add(h);
            top += 50;
        }

        void RunScript(string relPath, string args, bool keepOpen)
        {
            string script = Path.Combine(root, relPath);
            if (!File.Exists(script))
            {
                MessageBox.Show("Not found: " + script, "Lex OS", MessageBoxButtons.OK, MessageBoxIcon.Warning);
                return;
            }
            ProcessStartInfo psi = new ProcessStartInfo("powershell.exe");
            psi.Arguments = (keepOpen ? "-NoExit " : "") + "-NoProfile -ExecutionPolicy Bypass -File \"" + script + "\" " + args;
            psi.WorkingDirectory = root;
            psi.UseShellExecute = true;   // own console window (the scripts are interactive)
            try
            {
                Process.Start(psi);
                status.Text = "Started: " + relPath + " " + args;
            }
            catch (Exception ex) { MessageBox.Show(ex.Message, "Lex OS"); }
        }
    }
}
