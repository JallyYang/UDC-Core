"""Full-width anchor and delta inputs, independent of the packet size limit."""
from random import Random
import sys

from uddc_generate import decor_formats, rows, widths


def vectors():
    rng = Random(73291)
    for trial in range(128):
        for decor in (False, True):
            for fmt, channels in widths.items():
                stride = sum(channels)
                row = 1 if fmt == 14 else rows.get(fmt, 4)
                samples = 0
                pixels = 0
                planes = []
                for c, w in enumerate(channels):
                    count = (6 if c == 0 else 5) if fmt == 14 else 512 // stride
                    mask = (1 << w) - 1
                    plane = []
                    for k in range(count):
                        pos = k * stride + sum(channels[:c])
                        value = rng.getrandbits(w)
                        if trial == 0:
                            value = mask
                        elif trial == 1:
                            value = 1 if k else mask
                        elif trial == 2:
                            value = 1 << (w - 1)
                        samples |= value << pos
                        if k:
                            value += plane[k-1 if k % row else k-row]
                        plane.append(value & mask)
                    planes.append(plane)
                for c, (w, plane) in enumerate(zip(channels, planes)):
                    for k, value in enumerate(plane):
                        if decor and fmt in decor_formats and c in (0, 2):
                            value += planes[1][k] >> (1 if fmt == 9 and c == 2 else 0)
                        pos = k * stride + sum(channels[:c])
                        pixels |= (value & ((1 << w) - 1)) << pos
                yield f'{fmt:x} {int(decor)} {samples:0128x} {pixels:0128x}'


if __name__ == '__main__':
    with open(sys.argv[1], 'w') as output:
        for vector in vectors():
            print(vector, file=output)
