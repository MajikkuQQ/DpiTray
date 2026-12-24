using System.Diagnostics;
using System.Net.NetworkInformation;
using System.Text;
using System.Text.RegularExpressions;

namespace DpiTray;

internal sealed class TestTarget
{
    public string Name { get; init; } = "";
    public string? Url { get; init; }
    public string PingTarget { get; init; } = "";
}

internal sealed class TargetCheckResult
{
    public string Name { get; init; } = "";
    public string Http { get; init; } = "";
    public string Tls12 { get; init; } = "";
    public string Tls13 { get; init; } = "";
    public string Ping { get; init; } = "";
    public bool HttpOk => Http == "OK";
    public bool Tls12Ok => Tls12 == "OK";
    public bool PingOk => Ping.EndsWith("ms", StringComparison.OrdinalIgnoreCase);
}

internal sealed class StrategyTestResult
{
    public string Id { get; init; } = "";
    public string Name { get; init; } = "";
    public bool Started { get; set; }
    public string? Error { get; set; }
    public List<TargetCheckResult> Targets { get; } = new();
    public int HttpOk { get; set; }
    public int HttpErr { get; set; }
    public int HttpUnsup { get; set; }
    public int PingOk { get; set; }
    public int PingFail { get; set; }
    public int Score => HttpOk * 10 + PingOk - HttpErr * 3;
}

internal static class StrategyTester
{
    public static List<TestTarget> LoadTargets(string targetsPath)
    {
        var list = new List<TestTarget>();
        if (!File.Exists(targetsPath))
            return list;

        foreach (var raw in File.ReadAllLines(targetsPath))
        {
            var line = raw.Trim();
            if (line.Length == 0 || line.StartsWith('#') || line.StartsWith("###"))
                continue;

            var m = Regex.Match(line, @"^(\w+)\s*=\s*""([^""]+)""");
            if (!m.Success)
                continue;

            var name = m.Groups[1].Value;
            var value = m.Groups[2].Value;
            if (value.StartsWith("PING:", StringComparison.OrdinalIgnoreCase))
            {
                list.Add(new TestTarget
                {
                    Name = name,
                    PingTarget = value[5..].Trim()
                });
            }
            else
            {
                var host = Regex.Replace(value, @"^https?://", "", RegexOptions.IgnoreCase);
                host = Regex.Replace(host, "/.*$", "");
                list.Add(new TestTarget
                {
                    Name = name,
                    Url = value,
                    PingTarget = host
                });
            }
        }

        return list;
    }

    public static async Task<StrategyTestResult> TestStrategyAsync(
        WinwsRunner runner,
        StrategyDefinition strategy,
        string listsDir,
        IReadOnlyList<TestTarget> targets,
        IProgress<string>? progress,
        CancellationToken ct)
    {
        var result = new StrategyTestResult { Id = strategy.Id, Name = strategy.Name };
        progress?.Report("Запуск: " + strategy.Name);

        try
        {
            runner.Start(strategy, listsDir);
            result.Started = true;
        }
        catch (Exception ex)
        {
            result.Started = false;
            result.Error = ex.Message;
            runner.Stop();
            return result;
        }

        await Task.Delay(800, ct);

        foreach (var target in targets)
        {
            ct.ThrowIfCancellationRequested();
            progress?.Report(strategy.Name + " → " + target.Name);
            var check = await CheckTargetAsync(target, ct);
            result.Targets.Add(check);

            if (target.Url != null)
            {
                CountHttp(check.Http, result);
                CountHttp(check.Tls12, result);
                CountHttp(check.Tls13, result);
            }

            if (check.PingOk) result.PingOk++;
            else result.PingFail++;
        }

        runner.Stop();
        await Task.Delay(400, ct);
        return result;
    }

    private static void CountHttp(string token, StrategyTestResult result)
    {
        if (token == "OK") result.HttpOk++;
        else if (token == "UNSUP") result.HttpUnsup++;
        else if (!string.IsNullOrEmpty(token) && token != "n/a") result.HttpErr++;
    }

    private static async Task<TargetCheckResult> CheckTargetAsync(TestTarget target, CancellationToken ct)
    {
        string http = "n/a", tls12 = "n/a", tls13 = "n/a";
        if (!string.IsNullOrEmpty(target.Url))
        {
            http = await CurlCheckAsync(target.Url, new[] { "--http1.1" }, ct);
            tls12 = await CurlCheckAsync(target.Url, new[] { "--tlsv1.2", "--tls-max", "1.2" }, ct);
            tls13 = await CurlCheckAsync(target.Url, new[] { "--tlsv1.3", "--tls-max", "1.3" }, ct);
        }

        var ping = await PingAsync(target.PingTarget, ct);
        return new TargetCheckResult
        {
            Name = target.Name,
            Http = http,
            Tls12 = tls12,
            Tls13 = tls13,
            Ping = ping
        };
    }

    private static async Task<string> CurlCheckAsync(string url, string[] extra, CancellationToken ct)
    {
        try
        {
            var psi = new ProcessStartInfo
            {
                FileName = "curl.exe",
                UseShellExecute = false,
                CreateNoWindow = true,
                RedirectStandardOutput = true,
                RedirectStandardError = true
            };
            psi.ArgumentList.Add("-q");
            psi.ArgumentList.Add("--noproxy");
            psi.ArgumentList.Add("*");
            psi.ArgumentList.Add("-I");
            psi.ArgumentList.Add("-s");
            psi.ArgumentList.Add("-m");
            psi.ArgumentList.Add("4");
            psi.ArgumentList.Add("--connect-timeout");
            psi.ArgumentList.Add("2");
            psi.ArgumentList.Add("-o");
            psi.ArgumentList.Add("NUL");
            psi.ArgumentList.Add("-w");
            psi.ArgumentList.Add("%{http_code}");
            psi.ArgumentList.Add("--show-error");
            foreach (var a in extra)
                psi.ArgumentList.Add(a);
            psi.ArgumentList.Add(url);

            using var p = Process.Start(psi);
            if (p == null)
                return "ERROR";

            var stdoutTask = p.StandardOutput.ReadToEndAsync(ct);
            var stderrTask = p.StandardError.ReadToEndAsync(ct);
            await p.WaitForExitAsync(ct);
            var stderr = await stderrTask;
            _ = await stdoutTask;

            if (Regex.IsMatch(stderr, "Could not resolve host|certificate|SSL certificate problem|self[- ]?signed|certificate verify failed", RegexOptions.IgnoreCase))
                return "SSL";
            if (p.ExitCode == 35 || Regex.IsMatch(stderr, "not supported|unsupported protocol|TLS.*not supported|schannel", RegexOptions.IgnoreCase))
                return "UNSUP";
            return p.ExitCode == 0 ? "OK" : "ERROR";
        }
        catch
        {
            return "ERROR";
        }
    }

    private static async Task<string> PingAsync(string host, CancellationToken ct)
    {
        if (string.IsNullOrWhiteSpace(host))
            return "n/a";
        try
        {
            using var ping = new Ping();
            var reply = await ping.SendPingAsync(host, 1000);
            ct.ThrowIfCancellationRequested();
            return reply.Status == IPStatus.Success ? reply.RoundtripTime + " ms" : "Timeout";
        }
        catch
        {
            return "Timeout";
        }
    }

    public static string FormatReport(IReadOnlyList<StrategyTestResult> results)
    {
        var sb = new StringBuilder();
        sb.AppendLine("DpiTray strategy test  " + DateTime.Now.ToString("s"));
        sb.AppendLine();
        foreach (var r in results)
        {
            sb.AppendLine("=== " + r.Name + " ===");
            if (!r.Started)
            {
                sb.AppendLine("START FAILED: " + r.Error);
                sb.AppendLine();
                continue;
            }

            foreach (var t in r.Targets)
            {
                sb.AppendLine(
                    t.Name.PadRight(22) +
                    " HTTP:" + t.Http.PadRight(6) +
                    " TLS1.2:" + t.Tls12.PadRight(6) +
                    " TLS1.3:" + t.Tls13.PadRight(6) +
                    " Ping:" + t.Ping);
            }

            sb.AppendLine(
                "Итого: HTTP OK " + r.HttpOk +
                ", ERR " + r.HttpErr +
                ", UNSUP " + r.HttpUnsup +
                ", Ping OK " + r.PingOk +
                ", Fail " + r.PingFail);
            sb.AppendLine();
        }

        var best = PickBest(results);
        if (best != null)
            sb.AppendLine("Лучшая стратегия: " + best.Name);
        return sb.ToString();
    }

    public static StrategyTestResult? PickBest(IReadOnlyList<StrategyTestResult> results)
    {
        return results
            .Where(r => r.Started)
            .OrderByDescending(r => r.HttpOk)
            .ThenBy(r => r.HttpErr)
            .ThenByDescending(r => r.PingOk)
            .FirstOrDefault();
    }
}
