import socket
import sys

# Prevent urllib/argostranslate from hanging indefinitely on stalled sockets during startup.
socket.setdefaulttimeout(10)

from libretranslate.main import main

if __name__ == "__main__":
    sys.exit(main())
