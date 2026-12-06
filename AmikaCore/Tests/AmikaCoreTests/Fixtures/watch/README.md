# Watch wire fixtures

Recorded WatchConnectivity dictionaries, decoded and written back by the tests (made-up ids and times only).

- `setup_hello.json`: the iPhone's hello (sendMessage with a reply handler); `setup_hello_ack.json` is the Watch's
  answer. "Connected" on the iPhone's Setup card only after that answer (EasySetupTests).
- `setup_status_finish.json`, `setup_status_mind.json`, `setup_status_ready.json`: the iPhone's setup stage in the
  application context, under the `setup` key next to the settings; the Watch's Home shows one line for each.
