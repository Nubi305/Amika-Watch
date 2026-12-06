"""Moves Python's wall clock by AMIKA_CLOCK_SHIFT seconds, for tools/other-day/run_days.sh only.

Loaded through PYTHONPATH (Python imports sitecustomize at start). It shifts time.time / time_ns, the no-argument forms
of time.localtime / gmtime / ctime / strftime, and datetime.now / today / utcnow / date.today. Monotonic clocks are not
moved. Unset: nothing is patched; set to 0 it patches with no shift (the control run: a failure there is the shim's).
datetime.date / datetime.datetime become plain subclasses (no metaclass: pydantic.v1 derives a class from date with its
own metaclass, and a second one conflicts). A datetime made by C code outside these classes is then not an instance of
the patched name. Test runs only: nothing in the apps imports this.
"""
import os

_SET = "AMIKA_CLOCK_SHIFT" in os.environ
_SHIFT = float(os.environ.get("AMIKA_CLOCK_SHIFT") or 0)

if _SET:
    import datetime as _dt
    import time as _time

    _real_time, _real_time_ns = _time.time, _time.time_ns
    _real_localtime, _real_gmtime, _real_ctime, _real_strftime = _time.localtime, _time.gmtime, _time.ctime, _time.strftime

    def _now() -> float:
        return _real_time() + _SHIFT

    _time.time = _now
    _time.time_ns = lambda: _real_time_ns() + int(_SHIFT * 1_000_000_000)
    _time.localtime = lambda secs=None: _real_localtime(_now() if secs is None else secs)
    _time.gmtime = lambda secs=None: _real_gmtime(_now() if secs is None else secs)
    _time.ctime = lambda secs=None: _real_ctime(_now() if secs is None else secs)
    _time.strftime = lambda fmt, t=None: _real_strftime(fmt, _real_localtime(_now()) if t is None else t)

    _RealDate, _RealDateTime = _dt.date, _dt.datetime

    class date(_RealDate):
        @classmethod
        def today(cls):
            return cls.fromtimestamp(_now())

    class datetime(_RealDateTime):
        @classmethod
        def now(cls, tz=None):
            return cls.fromtimestamp(_now(), tz)

        @classmethod
        def today(cls):
            return cls.fromtimestamp(_now())

        @classmethod
        def utcnow(cls):
            return cls.fromtimestamp(_now(), _dt.timezone.utc).replace(tzinfo=None)

    _dt.date, _dt.datetime = date, datetime
