import pytest
from hello import main


def test_prints_hello_world(capsys: pytest.CaptureFixture[str]) -> None:
    main()
    assert capsys.readouterr().out == "Hello world!\n"
