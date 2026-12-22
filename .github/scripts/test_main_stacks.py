"""main_stacks.py: the main thread's heavy path from a macOS `sample` file."""
import importlib.util
from pathlib import Path

spec = importlib.util.spec_from_file_location("main_stacks", Path(__file__).with_name("main_stacks.py"))
ms = importlib.util.module_from_spec(spec)
spec.loader.exec_module(ms)

SAMPLE = """Analysis of sampling Amika (pid 83419) every 1 millisecond
Call graph:
    1800 Thread_31f39   DispatchQueue_1: com.apple.main-thread  (serial)
    + 1800 start  (in dyld) + 6076  [0x1]
    +   1800 main  (in Amika) + 40  [0x2]
    +     1700 CFRunLoopRun  (in CoreFoundation) + 900  [0x3]
    +     ! 1650 ChatView.body.getter  (in Amika) + 12  [0x4]
    +     ! : 1600 TextLayout.measure  (in SwiftUI) + 8  [0x5]
    +     ! 50 mach_msg  (in libsystem_kernel.dylib) + 8  [0x6]
    +     100 tiny  (in Amika) + 1  [0x7]
    1800 Thread_32000   DispatchQueue_2: llama  (serial)
    + 1800 llama_decode  (in llama) + 1  [0x8]
    900 Thread_33000
    + 900 BrainSession.turn  (in Amika) + 4  [0x9]
    +   880 BrainReply.read  (in Amika) + 8  [0xa]
    700 Thread_34000
    + 700 Task.run  (in Amika) + 4  [0xb]
    +   690 __psynch_cvwait  (in libsystem_kernel.dylib) + 8  [0xc]

Total number in stack (recursive counted multiple times):
"""


def test_it_keeps_the_frames_that_held_the_main_thread():
    out = ms.main_path(SAMPLE)
    assert out[0] == "main thread: 1800 samples"
    text = "\n".join(out)
    assert "ChatView.body.getter" in text and "TextLayout.measure" in text
    assert "tiny" not in text and "mach_msg" not in text  # under 30% of the samples
    assert "llama_decode" not in text  # another thread


def test_no_main_thread_gives_nothing():
    assert ms.main_path("Call graph:\n    10 Thread_1   DispatchQueue_2: x  (serial)\n") == []


def test_the_command_labels_each_file(tmp_path, capsys):
    f = tmp_path / "163749.txt"
    f.write_text(SAMPLE)
    (tmp_path / "163800.txt").write_text("nothing")
    assert ms.main([str(f), str(tmp_path / "163800.txt")]) == 0
    out = capsys.readouterr().out
    assert "MAIN-STACK 163749" in out and "MAIN-STACK   main thread: 1800 samples" in out
    assert "MAIN-STACK   no main thread in this sample" in out


def test_a_busy_thread_in_the_app_is_printed_and_a_parked_one_is_not():
    text = "\n".join(ms.main_path(SAMPLE))
    assert "busy thread Thread_33000: 900 samples" in text and "BrainReply.read" in text
    assert "Thread_34000" not in text  # parked in a wait
    assert "llama_decode" not in text  # busy, but none of the app's own code


def test_a_file_says_when_it_was_really_taken(tmp_path, capsys):
    f = tmp_path / "late-040634.txt"
    f.write_text("Analysis of sampling Amika\nDate/Time:       2001-01-01 04:06:47.120 +0000\n" + SAMPLE)
    assert ms.main([str(f)]) == 0
    assert "MAIN-STACK late-040634 taken=04:06:47.120\n" in capsys.readouterr().out
    assert ms.taken(SAMPLE) == "unknown"


def test_a_thread_handing_work_to_main_is_named_however_short():
    # Compile 50960220952: main asleep, its queue full. The thread that should have woken it is what the next probe needs.
    pusher = """    1800 Thread_35000   DispatchQueue_9: amika.learn  (serial)
    + 1795 __psynch_cvwait  (in libsystem_kernel.dylib) + 8  [0xd]
    + 5 BrainLearner.told  (in Amika) + 4  [0xe]
    +   5 _dispatch_main_queue_push  (in libdispatch.dylib) + 80  [0xf]
    +     5 _dispatch_runloop_queue_poke  (in libdispatch.dylib) + 20  [0x10]
"""
    text = "\n".join(ms.main_path(SAMPLE.replace("\nTotal number", pusher + "\nTotal number")))
    assert "handing to main Thread_35000" in text and "BrainLearner.told" in text and "_dispatch_main_queue_push" in text
    assert "__psynch_cvwait" not in text  # a sibling branch, not on the way there
    assert "handing to main" not in "\n".join(ms.main_path(SAMPLE))
