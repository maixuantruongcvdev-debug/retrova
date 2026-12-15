"""A small Game Boy assembler: just the instructions these games use.

Part of Retrova, AGPL-3.0.

Lines hold `NAME EQU value`, `label:`, `.local:`, `db`/`dw` or one
instruction. Values are $hex, decimal, names, and sums of those.
"""
import re

R8 = ["b", "c", "d", "e", "h", "l", "[hl]", "a"]
R16 = ["bc", "de", "hl", "sp"]
STACK = ["bc", "de", "hl", "af"]
CC = ["nz", "z", "nc", "c"]
ALU = ["add", "adc", "sub", "sbc", "and", "xor", "or", "cp"]
PLAIN = {
    "nop": 0x00, "rlca": 0x07, "rrca": 0x0F, "rla": 0x17, "rra": 0x1F, "daa": 0x27, "cpl": 0x2F,
    "scf": 0x37, "ccf": 0x3F, "ret": 0xC9, "di": 0xF3, "ei": 0xFB,
}
TO_A = {"[bc]": 0x0A, "[de]": 0x1A, "[hl+]": 0x2A, "[hl-]": 0x3A}
FROM_A = {"[bc]": 0x02, "[de]": 0x12, "[hl+]": 0x22, "[hl-]": 0x32}
BITS = {"bit": 0x40, "res": 0x80, "set": 0xC0}


class Assembler:
    def __init__(self, names):
        self.names = dict(names)

    def assemble(self, text, origin):
        """Two passes: the first finds the labels, the second uses them."""
        for self.final in (False, True):
            self.out, self.origin, self.scope = bytearray(), origin, ""
            for number, line in enumerate(text.splitlines(), 1):
                line = line.split(";")[0].strip()
                if not line:
                    continue
                try:
                    self._line(line)
                except (ValueError, KeyError, IndexError) as e:
                    raise SystemExit(f"line {number}: {line}: {e!r}")
        return bytes(self.out)

    @property
    def here(self):
        return self.origin + len(self.out)

    def _value(self, text):
        total, sign = 0, 1
        for part in re.findall(r"[+-]|[^\s+-]+", text):
            if part in "+-":
                sign = 1 if part == "+" else -1
                continue
            if part[0] == "$":
                v = int(part[1:], 16)
            elif part[0].isdigit():
                v = int(part)
            else:
                name = self.scope + part if part[0] == "." else part
                if name not in self.names:
                    if self.final:
                        raise KeyError(name)
                    v = 0
                else:
                    v = self.names[name]
            total, sign = total + sign * v, 1
        return total

    def _byte(self, text):
        v = self._value(text)
        if self.final and not -128 <= v <= 255:
            raise ValueError(f"{v} does not fit a byte")
        return v & 0xFF

    def _word(self, text):
        v = self._value(text) & 0xFFFF
        return v & 0xFF, v >> 8

    def _line(self, line):
        if m := re.fullmatch(r"(\w+)\s+EQU\s+(.+)", line):
            self.names[m[1]] = self._value(m[2])
            return
        if m := re.fullmatch(r"(\.?\w+):", line):
            name = m[1]
            if name[0] == ".":
                name = self.scope + name
            else:
                self.scope = name
            self.names[name] = self.here
            return
        op, _, rest = line.partition(" ")
        args = [a.strip() for a in rest.split(",")] if rest.strip() else []
        if op == "db":
            self.out += bytes(self._byte(a) for a in args)
        elif op == "dw":
            for a in args:
                self.out += bytes(self._word(a))
        else:
            self.out += bytes(self._code(op, args))

    def _code(self, op, a):
        if op in PLAIN and not a:
            return [PLAIN[op]]
        if op == "ld":
            return self._load(*a)
        if op == "ldh":
            if a[0] == "a":
                return [0xF0, self._value(a[1][1:-1]) & 0xFF]
            return [0xE0, self._value(a[0][1:-1]) & 0xFF]
        if op in ("inc", "dec"):
            d = op == "dec"
            if a[0] in R8:
                return [0x04 + R8.index(a[0]) * 8 + d]
            return [0x03 + R16.index(a[0]) * 16 + 8 * d]
        if op == "add" and a[0] == "hl":
            return [0x09 + R16.index(a[1]) * 16]
        if op in ALU:
            n, x = ALU.index(op), a[-1]
            if x in R8:
                return [0x80 + n * 8 + R8.index(x)]
            return [0xC6 + n * 8, self._byte(x)]
        if op == "jr":
            code = 0x18 if len(a) == 1 else 0x20 + CC.index(a[0]) * 8
            step = self._value(a[-1]) - self.here - 2
            if self.final and not -128 <= step <= 127:
                raise ValueError("too far for jr")
            return [code, step & 0xFF]
        if op in ("jp", "call"):
            call = op == "call"
            if a == ["hl"]:
                return [0xE9]
            if len(a) == 1:
                code = 0xCD if call else 0xC3
            else:
                code = (0xC4 if call else 0xC2) + CC.index(a[0]) * 8
            return [code, *self._word(a[-1])]
        if op == "ret":
            return [0xC0 + CC.index(a[0]) * 8]
        if op in ("push", "pop"):
            return [(0xC5 if op == "push" else 0xC1) + STACK.index(a[0]) * 16]
        if op in BITS:
            return [0xCB, BITS[op] + int(a[0]) * 8 + R8.index(a[1])]
        if op == "swap":
            return [0xCB, 0x30 + R8.index(a[0])]
        raise ValueError("unknown instruction")

    def _load(self, to, of):
        if to in R8 and of in R8:
            return [0x40 + R8.index(to) * 8 + R8.index(of)]
        if to == "a" and of in TO_A:
            return [TO_A[of]]
        if of == "a" and to in FROM_A:
            return [FROM_A[to]]
        if to == "a" and of[0] == "[":
            return [0xFA, *self._word(of[1:-1])]
        if of == "a" and to[0] == "[":
            return [0xEA, *self._word(to[1:-1])]
        if to in R16:
            return [0x01 + R16.index(to) * 16, *self._word(of)]
        return [0x06 + R8.index(to) * 8, self._byte(of)]
