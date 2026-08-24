import json
from datetime import datetime
from jinja2 import Template
from automation.config.config import Config
from automation.utils.logger import logger

HTML_TEMPLATE = """
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Enterprise Automation Test Report</title>
    <style>
        :root {
            --bg-primary: #0f172a;
            --bg-secondary: #1e293b;
            --text-main: #f8fafc;
            --text-muted: #94a3b8;
            --pass-color: #22c55e;
            --fail-color: #ef4444;
            --skip-color: #eab308;
            --border-color: #334155;
        }
        body {
            font-family: 'Segoe UI', system-ui, -apple-system, sans-serif;
            background-color: var(--bg-primary);
            color: var(--text-main);
            margin: 0;
            padding: 24px;
        }
        .header {
            display: flex;
            justify-content: space-between;
            align-items: center;
            border-bottom: 2px solid var(--border-color);
            padding-bottom: 16px;
            margin-bottom: 24px;
        }
        .title h1 { margin: 0; font-size: 24px; color: #38bdf8; }
        .title p { margin: 4px 0 0 0; color: var(--text-muted); font-size: 14px; }
        .metrics-grid {
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(180px, 1fr));
            gap: 16px;
            margin-bottom: 24px;
        }
        .card {
            background-color: var(--bg-secondary);
            border: 1px solid var(--border-color);
            border-radius: 8px;
            padding: 16px;
            text-align: center;
        }
        .card .value { font-size: 28px; font-weight: bold; margin-top: 8px; }
        .card.pass .value { color: var(--pass-color); }
        .card.fail .value { color: var(--fail-color); }
        .card.skip .value { color: var(--skip-color); }
        
        .table-container {
            background-color: var(--bg-secondary);
            border: 1px solid var(--border-color);
            border-radius: 8px;
            overflow-x: auto;
        }
        table {
            width: 100%;
            border-collapse: collapse;
            text-align: left;
            font-size: 14px;
        }
        th, td {
            padding: 12px 16px;
            border-bottom: 1px solid var(--border-color);
        }
        th { background-color: #0f172a; color: var(--text-muted); text-transform: uppercase; font-size: 12px; }
        tr:hover { background-color: rgba(255,255,255,0.02); }
        .badge {
            padding: 4px 8px;
            border-radius: 4px;
            font-size: 11px;
            font-weight: bold;
            display: inline-block;
        }
        .badge-pass { background: rgba(34, 197, 94, 0.2); color: var(--pass-color); }
        .badge-fail { background: rgba(239, 68, 68, 0.2); color: var(--fail-color); }
        .badge-skip { background: rgba(234, 179, 8, 0.2); color: var(--skip-color); }
    </style>
</head>
<body>
    <div class="header">
        <div class="title">
            <h1>LocalPro Automation Test Report</h1>
            <p>Live Target: <a href="{{ base_url }}" style="color:#38bdf8;" target="_blank">{{ base_url }}</a> | Executed: {{ timestamp }}</p>
        </div>
        <div>
            <span class="badge {{ 'badge-pass' if pass_rate >= 95 else 'badge-fail' }}" style="font-size: 16px; padding: 8px 16px;">
                STATUS: {{ 'PASS' if pass_rate >= 95 else 'FAIL' }} ({{ pass_rate }}%)
            </span>
        </div>
    </div>

    <div class="metrics-grid">
        <div class="card">
            <div style="color:var(--text-muted);">Total Tests</div>
            <div class="value">{{ total }}</div>
        </div>
        <div class="card pass">
            <div style="color:var(--text-muted);">Passed</div>
            <div class="value">{{ passed }}</div>
        </div>
        <div class="card fail">
            <div style="color:var(--text-muted);">Failed</div>
            <div class="value">{{ failed }}</div>
        </div>
        <div class="card skip">
            <div style="color:var(--text-muted);">Skipped</div>
            <div class="value">{{ skipped }}</div>
        </div>
        <div class="card">
            <div style="color:var(--text-muted);">Duration</div>
            <div class="value" style="color:#38bdf8;">{{ duration }}s</div>
        </div>
    </div>

    <h2>Execution Details</h2>
    <div class="table-container">
        <table>
            <thead>
                <tr>
                    <th>Test ID</th>
                    <th>Module</th>
                    <th>Test Name</th>
                    <th>Priority</th>
                    <th>Status</th>
                    <th>Duration</th>
                    <th>Failure Reason</th>
                </tr>
            </thead>
            <tbody>
                {% for test in tests %}
                <tr>
                    <td><code>{{ test['Test ID'] }}</code></td>
                    <td>{{ test['Module'] }}</td>
                    <td>{{ test['Test Name'] }}</td>
                    <td>{{ test['Priority'] }}</td>
                    <td>
                        <span class="badge badge-{{ test['Status']|lower }}">
                            {{ test['Status'] }}
                        </span>
                    </td>
                    <td>{{ test['Execution Time'] }}s</td>
                    <td style="color:var(--fail-color); font-size:12px;">{{ test.get('Failure Reason', '-') }}</td>
                </tr>
                {% endfor %}
            </tbody>
        </table>
    </div>
</body>
</html>
"""

class HTMLReporter:
    """Utility to generate execution-report.html and dashboard.html."""

    @staticmethod
    def generate_html_reports(results_list, total_duration):
        """Generate interactive HTML reports and JSON summary."""
        total = len(results_list)
        passed = sum(1 for t in results_list if t.get("Status") in ["PASSED", "PASS"])
        failed = sum(1 for t in results_list if t.get("Status") in ["FAILED", "FAIL"])
        skipped = sum(1 for t in results_list if t.get("Status") in ["SKIPPED", "SKIP"])
        pass_rate = round((passed / total * 100), 2) if total > 0 else 0.0

        context = {
            "base_url": Config.BASE_URL,
            "timestamp": datetime.now().strftime("%Y-%m-%d %H:%M:%S"),
            "total": total,
            "passed": passed,
            "failed": failed,
            "skipped": skipped,
            "pass_rate": pass_rate,
            "duration": round(total_duration, 2),
            "tests": results_list
        }

        template = Template(HTML_TEMPLATE)
        rendered_html = template.render(context)

        # 1. execution-report.html
        report_path = Config.HTML_DIR / "execution-report.html"
        with open(report_path, "w", encoding="utf-8") as f:
            f.write(rendered_html)

        # 2. dashboard.html
        dashboard_path = Config.HTML_DIR / "dashboard.html"
        with open(dashboard_path, "w", encoding="utf-8") as f:
            f.write(rendered_html)

        # 3. JSON Export: execution-results.json
        json_path = Config.JSON_DIR / "execution-results.json"
        with open(json_path, "w", encoding="utf-8") as f:
            json.dump(context, f, indent=2)

        logger.info(f"Generated HTML reports at {report_path} and JSON at {json_path}")
