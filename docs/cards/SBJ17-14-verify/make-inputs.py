# Verify SBJ17-14: the input sweep for the side-by-side run. Writes inputs/<name>.csv (bytes as written).
import os, random, sys
out = sys.argv[1]
os.makedirs(out, exist_ok=True)
H = "orderId,productId,region,qty,amount\n"
def w(name, text, crlf=False, enc="utf-8"):
    data = text.replace("\n", "\r\n") if crlf else text
    with open(os.path.join(out, name + ".csv"), "wb") as f:
        f.write(data.encode(enc))
repo = sys.argv[2]
for n in ("sales-20261113", "sales-20261115", "sales-bad"):
    with open(os.path.join(repo, "sample-data", n + ".csv"), "rb") as s, open(os.path.join(out, n + ".csv"), "wb") as d:
        d.write(s.read())
g15 = open(os.path.join(repo, "sample-data", "sales-20261115.csv"), encoding="utf-8").read().splitlines()
rows = g15[1:]
w("g15-reversed", H + "\n".join(reversed(rows)) + "\n")
w("g15-crlf", H + "\n".join(rows) + "\n", crlf=True)
w("g15-no-final-newline", H + "\n".join(rows))
w("header-only", H)
w("one-row", H + "A1,P1,EU,1,1.00\n")
w("ties", H + "".join(f"T{i},P{i%3},EU,1,{a}\n" for i, a in enumerate(
    ["0.005", "0.015", "0.025", "2.675", "1.005", "0.125", "0.375", "1.115", "0.045", "10.555"])))
w("extra-decimals", H + "A1,P1,EU,3,10.123456789\nA2,P1,EU,1,0.3333333333333\nA3,P2,US,7,0.1\nA4,P2,US,3,0.2\n")
w("negative", H + "A1,P1,EU,-2,-10.50\nA2,P1,EU,3,15.75\nA3,P2,US,0,0.00\nA4,P2,US,-1,4.00\n")
w("large", H + "A1,P1,EU,2147483647,99999999999999.99\nA2,P1,EU,1,99999999999999.99\nA3,P2,US,1000000,1E+3\nA4,P3,US,5,123456789012345678.12\n")
w("zero-and-blank", H + "A1,P1,EU,0,0\nA2,P1,EU,,5.00\nA3,P2,US,1,\nA4,,US,1,1.00\n,P3,APAC,1,1.00\n")
w("malformed-columns", H + "A1,P1,EU,2\nA2,P1,EU,3,15.75,extra\nA3,P2,US,1,4.00\n")
w("spaces", H + "A1, P1 ,EU , 2 , 10.50\nA2,P1,EU,3,15.75 \n")
w("unicode", H + "A1,Pé,Zürich,2,10.50\nA2,产品,亚洲,3,15.75\nA3,\"P,1\",EU,1,4.00\nA4,Pé,Zürich,1,1.00\n")
w("case-order", H + "A1,p1,eu,1,1.00\nA2,P1,EU,1,2.00\nA3,_x,EU,1,3.00\nA4,Z9,eu,1,4.00\nA5,a1,US,1,5.00\nA6,10,US,1,6.00\nA7,9,US,1,7.00\n")
w("duplicates", H + "A1,P1,EU,2,10.50\nA1,P1,EU,2,10.50\nA1,P1,EU,5,99.00\n")
w("latin1-bytes", H + "A1,Pé,Zürich,2,10.50\n", enc="latin-1")
w("exponent-and-comma", H + "A1,P1,EU,1,1.5e2\nA2,P1,EU,1,\"1,50\"\nA3,P2,US,1,.5\nA4,P2,US,1,+3.25\n")
rnd = random.Random(1714)
regions = ["EU", "US", "APAC", "LATAM", "MEA"]
lines = [f"R{i},P{rnd.randint(1,40)},{rnd.choice(regions)},{rnd.randint(1,50)},{rnd.randint(1,99999)/100:.2f}" for i in range(3000)]
w("many-3000", H + "\n".join(lines) + "\n")
w("many-3000-shuffled", H + "\n".join(rnd.sample(lines, len(lines))) + "\n")
open(os.path.join(out, "zero-byte.csv"), "wb").close()
print(len(os.listdir(out)), "inputs")
