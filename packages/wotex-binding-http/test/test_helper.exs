# On a busy machine, a message between two processes can take longer than the usual 100 ms.
ExUnit.start(assert_receive_timeout: 1_000)
