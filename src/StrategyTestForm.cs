namespace DpiTray;

internal sealed class StrategyTestForm : Form
{
    private readonly WinwsRunner _runner;
    private readonly IReadOnlyList<StrategyDefinition> _strategies;
    private readonly string _listsDir;
    private readonly string _targetsPath;
    private readonly string _logDir;
    private readonly Action<string> _applyStrategy;
    private readonly DataGridView _grid;
    private readonly Label _status;
    private readonly Button _runAll;
    private readonly Button _runSelected;
    private readonly Button _applyBest;
    private readonly Button _cancel;
    private CancellationTokenSource? _cts;
    private List<StrategyTestResult> _lastResults = new();

    public StrategyTestForm(
        WinwsRunner runner,
        IReadOnlyList<StrategyDefinition> strategies,
        string listsDir,
        string targetsPath,
        string logDir,
        Action<string> applyStrategy)
    {
        _runner = runner;
        _strategies = strategies;
        _listsDir = listsDir;
        _targetsPath = targetsPath;
        _logDir = logDir;
        _applyStrategy = applyStrategy;

        Text = "DpiTray — тест стратегий";
        Width = 980;
        Height = 620;
        StartPosition = FormStartPosition.CenterScreen;
        MinimizeBox = false;

        _status = new Label
        {
            Dock = DockStyle.Top,
            Height = 42,
            Padding = new Padding(10, 10, 10, 0),
            Text = "Проверка как в Flowseal: для каждой стратегии запускается winws2 и проверяются Discord / YouTube / Google."
        };

        var buttons = new FlowLayoutPanel
        {
            Dock = DockStyle.Bottom,
            Height = 48,
            Padding = new Padding(8),
            FlowDirection = FlowDirection.LeftToRight
        };

        _runAll = new Button { Text = "Проверить все", AutoSize = true };
        _runSelected = new Button { Text = "Проверить выбранную", AutoSize = true };
        _applyBest = new Button { Text = "Включить лучшую", AutoSize = true, Enabled = false };
        _cancel = new Button { Text = "Стоп теста", AutoSize = true, Enabled = false };
        var close = new Button { Text = "Закрыть", AutoSize = true };

        _runAll.Click += async (_, _) => await RunAsync(all: true);
        _runSelected.Click += async (_, _) => await RunAsync(all: false);
        _applyBest.Click += (_, _) => ApplyBest();
        _cancel.Click += (_, _) => _cts?.Cancel();
        close.Click += (_, _) => Close();

        buttons.Controls.AddRange(new Control[] { _runAll, _runSelected, _applyBest, _cancel, close });

        _grid = new DataGridView
        {
            Dock = DockStyle.Fill,
            ReadOnly = true,
            AllowUserToAddRows = false,
            AllowUserToDeleteRows = false,
            AutoSizeColumnsMode = DataGridViewAutoSizeColumnsMode.Fill,
            SelectionMode = DataGridViewSelectionMode.FullRowSelect,
            MultiSelect = false
        };
        _grid.Columns.Add("name", "Стратегия");
        _grid.Columns.Add("httpOk", "HTTP OK");
        _grid.Columns.Add("httpErr", "ERR");
        _grid.Columns.Add("unsup", "UNSUP");
        _grid.Columns.Add("pingOk", "Ping OK");
        _grid.Columns.Add("discord", "Discord");
        _grid.Columns.Add("youtube", "YouTube");
        _grid.Columns.Add("start", "Старт");

        foreach (var s in _strategies)
            _grid.Rows.Add(s.Name, "", "", "", "", "", "", "");

        Controls.Add(_grid);
        Controls.Add(buttons);
        Controls.Add(_status);
    }

    private async Task RunAsync(bool all)
    {
        var targets = StrategyTester.LoadTargets(_targetsPath);
        if (targets.Count == 0)
        {
            MessageBox.Show("Не найден список целей:\n" + _targetsPath, "DpiTray");
            return;
        }

        var selected = new List<StrategyDefinition>();
        if (all)
        {
            selected.AddRange(_strategies);
        }
        else
        {
            if (_grid.CurrentRow == null)
            {
                MessageBox.Show("Выберите стратегию в таблице.", "DpiTray");
                return;
            }
            var name = Convert.ToString(_grid.CurrentRow.Cells[0].Value);
            var found = _strategies.FirstOrDefault(s => s.Name == name);
            if (found == null) return;
            selected.Add(found);
        }

        _cts = new CancellationTokenSource();
        SetBusy(true);
        _lastResults = new List<StrategyTestResult>();
        var wasRunning = _runner.IsRunning;
        _runner.Stop();

        var progress = new Progress<string>(msg => _status.Text = msg);

        try
        {
            foreach (var strategy in selected)
            {
                _cts.Token.ThrowIfCancellationRequested();
                var result = await StrategyTester.TestStrategyAsync(
                    _runner, strategy, _listsDir, targets, progress, _cts.Token);
                _lastResults.Add(result);
                UpdateRow(result);
            }

            Directory.CreateDirectory(_logDir);
            var reportPath = Path.Combine(_logDir, "strategy-test-last.txt");
            File.WriteAllText(reportPath, StrategyTester.FormatReport(_lastResults));

            var best = StrategyTester.PickBest(_lastResults);
            _applyBest.Enabled = best != null;
            _status.Text = best == null
                ? "Тест закончен. Рабочих стратегий не видно. Отчёт: " + reportPath
                : "Тест закончен. Лучшая: " + best.Name + ". Отчёт: " + reportPath;
        }
        catch (OperationCanceledException)
        {
            _runner.Stop();
            _status.Text = "Тест остановлен.";
        }
        catch (Exception ex)
        {
            _runner.Stop();
            MessageBox.Show(ex.Message, "DpiTray", MessageBoxButtons.OK, MessageBoxIcon.Error);
        }
        finally
        {
            SetBusy(false);
            if (wasRunning)
            {
                // не поднимаем старую стратегию автоматически — пользователь сам нажмёт Старт
            }
        }
    }

    private void UpdateRow(StrategyTestResult result)
    {
        foreach (DataGridViewRow row in _grid.Rows)
        {
            if (!string.Equals(Convert.ToString(row.Cells[0].Value), result.Name, StringComparison.Ordinal))
                continue;

            row.Cells[1].Value = result.HttpOk.ToString();
            row.Cells[2].Value = result.HttpErr.ToString();
            row.Cells[3].Value = result.HttpUnsup.ToString();
            row.Cells[4].Value = result.PingOk.ToString();
            row.Cells[5].Value = Summarize(result, "Discord");
            row.Cells[6].Value = Summarize(result, "YouTube");
            row.Cells[7].Value = result.Started ? "OK" : "FAIL";
            row.DefaultCellStyle.BackColor = result.Started && result.HttpErr == 0 && result.HttpOk > 0
                ? Color.Honeydew
                : result.Started ? Color.White : Color.MistyRose;
            break;
        }
    }

    private static string Summarize(StrategyTestResult result, string prefix)
    {
        var items = result.Targets.Where(t => t.Name.StartsWith(prefix, StringComparison.OrdinalIgnoreCase)).ToList();
        if (items.Count == 0) return "";
        var ok = items.Count(t => t.HttpOk || t.Tls12Ok);
        return ok + "/" + items.Count;
    }

    private void ApplyBest()
    {
        var best = StrategyTester.PickBest(_lastResults);
        if (best == null) return;
        _applyStrategy(best.Id);
        MessageBox.Show("Выбрана стратегия: " + best.Name + "\nНажмите Старт в трее.", "DpiTray");
    }

    private void SetBusy(bool busy)
    {
        _runAll.Enabled = !busy;
        _runSelected.Enabled = !busy;
        _cancel.Enabled = busy;
        UseWaitCursor = busy;
    }

    protected override void OnFormClosed(FormClosedEventArgs e)
    {
        _cts?.Cancel();
        base.OnFormClosed(e);
    }
}
