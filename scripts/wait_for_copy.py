"""Wait for the user to confirm that the device finished copying a file."""

import argparse
import os
import sys
import termios
import tty


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("filename")
    args = parser.parse_args()

    if not sys.stdin.isatty():
        print("Copy confirmation requires an interactive terminal.", file=sys.stderr)
        return 1

    descriptor = sys.stdin.fileno()
    settings = termios.tcgetattr(descriptor)
    try:
        tty.setcbreak(descriptor)
        # A key pressed during the transfer must not confirm completion.
        termios.tcflush(descriptor, termios.TCIFLUSH)
        print(f"Wait until the device shows {args.filename} has finished copying, "
              "then press Space to continue (Ctrl-C to stop).", flush=True)
        while True:
            key = os.read(descriptor, 1)
            if key == b" ":
                print()
                return 0
            if not key:
                print("\nCopy confirmation interrupted.", file=sys.stderr)
                return 1
    except KeyboardInterrupt:
        print("\nCopy confirmation cancelled.", file=sys.stderr)
        return 130
    finally:
        termios.tcsetattr(descriptor, termios.TCSADRAIN, settings)


if __name__ == "__main__":
    sys.exit(main())
