using System;
using System.Collections.Generic;
using System.IO;
using System.Management.Automation;
using System.Management.Automation.Runspaces;
using System.Runtime.InteropServices;
using System.Threading;
using System.Windows.Forms;

internal static class TradingServersLauncher
{
    [DllImport("shell32.dll", CharSet = CharSet.Unicode)]
    private static extern int SetCurrentProcessExplicitAppUserModelID(string id);

    [STAThread]
    private static int Main(string[] args)
    {
        string root = AppDomain.CurrentDomain.BaseDirectory;
        try
        {
            Marshal.ThrowExceptionForHR(SetCurrentProcessExplicitAppUserModelID("OpenAlgo.TradingServers"));
            var parameters = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
            for (int i = 0; i < args.Length; i += 2)
            {
                string name = args[i];
                if (i + 1 >= args.Length || (name != "-PrimaryRoot" && name != "-FyersRoot" && name != "-StateRoot"))
                    throw new ArgumentException("Invalid launcher arguments.");
                parameters.Add(name.Substring(1), Path.GetFullPath(args[i + 1]));
            }

            using (var runspace = RunspaceFactory.CreateRunspace())
            {
                runspace.ApartmentState = ApartmentState.STA;
                runspace.ThreadOptions = PSThreadOptions.UseCurrentThread;
                runspace.Open();
                using (var controller = PowerShell.Create())
                {
                    controller.Runspace = runspace;
                    controller.AddCommand(Path.Combine(root, "BrokerServers.ps1"));
                    foreach (var parameter in parameters)
                        controller.AddParameter(parameter.Key, parameter.Value);
                    controller.Invoke();
                    if (controller.HadErrors)
                        throw new InvalidOperationException(controller.Streams.Error[0].ToString());
                }
            }

            return 0;
        }
        catch (Exception error)
        {
            try { File.AppendAllText(Path.Combine(root, "launcher.log"), DateTime.Now.ToString("s") + " " + error + Environment.NewLine); }
            catch (IOException) { }
            catch (UnauthorizedAccessException) { }
            MessageBox.Show(error.Message, "Trading Servers", MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 1;
        }
    }
}
