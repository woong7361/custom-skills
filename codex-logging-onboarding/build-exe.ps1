param(
  [string]$OutputPath = "$PSScriptRoot\dist\codex-logging-onboarding-installer.exe"
)

$ErrorActionPreference = "Stop"

$PackageRoot = $PSScriptRoot
$InstallScript = Join-Path $PackageRoot "install.ps1"
$FilesRoot = Join-Path $PackageRoot "files"
$CscCandidates = @(
  (Join-Path $env:WINDIR "Microsoft.NET\Framework64\v4.0.30319\csc.exe"),
  (Join-Path $env:WINDIR "Microsoft.NET\Framework\v4.0.30319\csc.exe")
)
$Csc = $CscCandidates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1

if (!(Test-Path -LiteralPath $InstallScript)) {
  throw "install.ps1 was not found next to build-exe.ps1."
}

if (!(Test-Path -LiteralPath $FilesRoot)) {
  throw "files directory was not found next to build-exe.ps1."
}

if (!$Csc) {
  throw "The .NET Framework C# compiler was not found."
}

$OutputPath = [System.IO.Path]::GetFullPath($OutputPath)
$OutputDir = Split-Path -Parent $OutputPath
$BuildRoot = Join-Path $PackageRoot "build\exe"
$StageRoot = Join-Path $BuildRoot "stage"
$PayloadZip = Join-Path $BuildRoot "payload.zip"
$LauncherSource = Join-Path $BuildRoot "CodexLoggingOnboardingInstaller.cs"

New-Item -ItemType Directory -Force -Path $OutputDir, $BuildRoot | Out-Null
Get-ChildItem -LiteralPath $OutputDir -Filter "~codex-logging-onboarding-installer*" -File -ErrorAction SilentlyContinue |
  Remove-Item -Force
foreach ($ObsoleteFile in @("install.cmd", "package.sed")) {
  $ObsoletePath = Join-Path $BuildRoot $ObsoleteFile
  if (Test-Path -LiteralPath $ObsoletePath) {
    Remove-Item -LiteralPath $ObsoletePath -Force
  }
}
if (Test-Path -LiteralPath $StageRoot) {
  Remove-Item -LiteralPath $StageRoot -Recurse -Force
}
New-Item -ItemType Directory -Force -Path $StageRoot | Out-Null

Copy-Item -LiteralPath $InstallScript -Destination (Join-Path $StageRoot "install.ps1") -Force
Copy-Item -LiteralPath $FilesRoot -Destination (Join-Path $StageRoot "files") -Recurse -Force

if (Test-Path -LiteralPath $PayloadZip) {
  Remove-Item -LiteralPath $PayloadZip -Force
}
Compress-Archive -Path (Join-Path $StageRoot "*") -DestinationPath $PayloadZip -CompressionLevel Optimal

$Launcher = @'
using System;
using System.Diagnostics;
using System.IO;
using System.Reflection;

internal static class Program
{
    private static int Main(string[] args)
    {
        string root = Path.Combine(Path.GetTempPath(), "codex-logging-onboarding-" + Guid.NewGuid().ToString("N"));
        try
        {
            Directory.CreateDirectory(root);

            string zipPath = Path.Combine(root, "payload.zip");
            using (Stream input = Assembly.GetExecutingAssembly().GetManifestResourceStream("payload.zip"))
            {
                if (input == null)
                {
                    Console.Error.WriteLine("Installer payload was not found.");
                    return 1;
                }

                using (FileStream output = File.Create(zipPath))
                {
                    input.CopyTo(output);
                }
            }

            string scriptPath = Path.Combine(root, "install.ps1");
            string command =
                "$ErrorActionPreference='Stop'; " +
                "Expand-Archive -LiteralPath " + PsSingleQuote(zipPath) + " -DestinationPath " + PsSingleQuote(root) + " -Force; " +
                "& " + PsSingleQuote(scriptPath) + BuildPowerShellArgs(args) + "; " +
                "exit 0";

            ProcessStartInfo psi = new ProcessStartInfo();
            psi.FileName = "powershell.exe";
            psi.Arguments = "-NoProfile -ExecutionPolicy Bypass -Command " + CmdQuote(command);
            psi.UseShellExecute = false;

            Process process = Process.Start(psi);
            process.WaitForExit();

            if (process.ExitCode != 0)
            {
                Console.Error.WriteLine();
                Console.Error.WriteLine("Install failed with exit code " + process.ExitCode + ".");
                WaitForClose(true);
            }
            else
            {
                Console.WriteLine();
                Console.WriteLine("Press any key to close.");
                WaitForClose(false);
            }

            return process.ExitCode;
        }
        catch (Exception ex)
        {
            Console.Error.WriteLine("Install failed: " + ex.GetType().Name + ": " + ex.Message);
            return 1;
        }
        finally
        {
            try
            {
                if (Directory.Exists(root))
                {
                    Directory.Delete(root, true);
                }
            }
            catch
            {
            }
        }
    }

    private static string BuildPowerShellArgs(string[] args)
    {
        if (args == null || args.Length == 0)
        {
            return "";
        }

        string result = "";
        for (int i = 0; i < args.Length; i++)
        {
            result += " " + (IsPowerShellParameterName(args[i]) ? args[i] : PsSingleQuote(args[i]));
        }

        return result;
    }

    private static void WaitForClose(bool writePrompt)
    {
        if (Console.IsInputRedirected)
        {
            return;
        }

        if (writePrompt)
        {
            Console.Error.WriteLine("Press any key to close.");
        }

        Console.ReadKey(true);
    }

    private static bool IsPowerShellParameterName(string value)
    {
        if (String.IsNullOrEmpty(value) || value.Length < 2 || value[0] != '-')
        {
            return false;
        }

        for (int i = 1; i < value.Length; i++)
        {
            char c = value[i];
            if (!Char.IsLetterOrDigit(c) && c != '_')
            {
                return false;
            }
        }

        return true;
    }

    private static string PsSingleQuote(string value)
    {
        return "'" + value.Replace("'", "''") + "'";
    }

    private static string CmdQuote(string value)
    {
        return "\"" + value.Replace("\"", "\\\"") + "\"";
    }
}
'@
Set-Content -LiteralPath $LauncherSource -Value $Launcher -Encoding ASCII

& $Csc "/nologo" "/target:exe" "/out:$OutputPath" "/resource:$PayloadZip,payload.zip" $LauncherSource
if ($LASTEXITCODE -ne 0) {
  throw "C# compiler failed with exit code $LASTEXITCODE."
}

if (!(Test-Path -LiteralPath $OutputPath)) {
  throw "Compiler finished, but the expected output was not created: $OutputPath"
}

Get-Item -LiteralPath $OutputPath
