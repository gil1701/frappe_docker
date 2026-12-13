from pathlib import Path
from unittest.mock import patch

from patches.flow_server_restart import restart_after_migrate


def test_restart_after_migrate_uses_supervisorctl():
    with patch("patches.flow_server_restart.subprocess.run") as run:
        restart_after_migrate()

    run.assert_called_once_with(
        [
            "supervisorctl",
            "-c",
            "/etc/supervisor/flow-server.conf",
            "restart",
            "flow-server",
        ],
        check=True,
    )


def test_layered_supervisor_config_exposes_control_socket():
    containerfile = Path("images/layered/Containerfile").read_text(encoding="utf-8")

    assert "[unix_http_server]" in containerfile
    assert "file=/tmp/supervisor.sock" in containerfile
    assert "[rpcinterface:supervisor]" in containerfile
    assert "[supervisorctl]" in containerfile
    assert "serverurl=unix:///tmp/supervisor.sock" in containerfile