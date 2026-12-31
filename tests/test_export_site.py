import importlib.util
from pathlib import Path

spec = importlib.util.spec_from_file_location(
    "export_site", Path(__file__).parents[1] / "scripts" / "export_site.py"
)
export_site = importlib.util.module_from_spec(spec)
spec.loader.exec_module(export_site)


def test_cities_with_the_same_name_get_different_links():
    slugs = export_site.make_slugs([
        ("Bihar", "Aurangabad"), ("Maharashtra", "Aurangabad"), ("Tamil Nadu", "Navi Test (East)"),
    ])
    assert slugs["Bihar", "Aurangabad"] == "aurangabad-bihar"
    assert slugs["Maharashtra", "Aurangabad"] == "aurangabad-maharashtra"
    assert slugs["Tamil Nadu", "Navi Test (East)"] == "navi-test-east"
