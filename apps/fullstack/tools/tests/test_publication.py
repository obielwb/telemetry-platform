"""Regression tests for the public-release boundary."""

from importlib.util import module_from_spec, spec_from_file_location
from pathlib import Path

SPEC = spec_from_file_location(
    "check_publication", Path(__file__).parents[1] / "check_publication.py"
)
checker = module_from_spec(SPEC)
SPEC.loader.exec_module(checker)


def test_access_keys_are_reported_without_returning_the_value():
    value = "AK" + "IA" + "Z" * 16
    result = checker.findings(Path("sample.py"), value)
    assert result == ["cloud access key"]
    assert value not in str(result)


def test_standard_cloud_templates_and_example_domains_are_allowed():
    text = "arn:aws:iam::000000000000:role/example https://api.example.com"
    assert checker.findings(Path("sample.tf"), text) == []


def test_dataset_and_state_files_are_rejected():
    assert checker.findings(Path("events.parquet"), "")
    assert checker.findings(Path("terraform.tfstate"), "")
    assert checker.findings(Path(".env"), "")
    assert checker.findings(Path(".env.production"), "")
    assert checker.findings(Path("capture.jsonl"), "")
    assert checker.findings(Path("report.xlsx"), "")
    assert not checker.findings(Path(".env.example"), "")


def test_markdown_links_resolve_relative_to_document(tmp_path):
    document = tmp_path / "README.md"
    (tmp_path / "guide.md").touch()
    text = "[ok](guide.md#setup) [remote](https://example.com) [missing](absent.md)"
    assert checker.broken_links(document, text) == ["absent.md"]
