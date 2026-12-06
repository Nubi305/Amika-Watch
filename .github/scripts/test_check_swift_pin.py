import importlib.util
from pathlib import Path

spec = importlib.util.spec_from_file_location("pin", Path(__file__).with_name("check_swift_pin.py"))
pin = importlib.util.module_from_spec(spec)
spec.loader.exec_module(pin)


def test_the_pin_is_read_from_package_resolved():
    resolved = {"pins": [{"identity": "swift-asn1", "state": {"version": "1.7.6"}},
                         {"identity": "swift-crypto", "state": {"version": "4.5.2", "revision": "abc"}}]}
    assert pin.pin(resolved) == ("4.5.2", "abc")
    assert pin.pin({"pins": []}) is None


def test_a_pin_that_uses_nonexhaustive_fails_with_words():
    words = pin.problem("5.1.2", "Swift version 6.2.4", True)
    assert "5.1.2" in words and "6.2.0" in words and "4.5.2" in words
    assert pin.problem("4.5.2", "Swift version 6.2.4", False) is None


def test_the_committed_pin_passes():
    assert pin.main() == 0
