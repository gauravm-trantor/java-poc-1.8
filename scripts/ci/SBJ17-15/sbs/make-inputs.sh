#!/bin/bash
# Builds the side-by-side input set for SBJ17-15: the three sample files plus a sweep around them.
set -e
src="$1"; dst="$2"
rm -rf "$dst"; mkdir -p "$dst"
cp "$src"/sample-data/*.csv "$dst"/
h='orderId,productId,region,qty,amount'
: > "$dst/s01-zero-byte.csv"
printf '%s\n' "$h" > "$dst/s02-header-only.csv"
printf '%s\nB1,P1,EU,-2,10.50\n' "$h" > "$dst/s03-negative-qty.csv"
printf '%s\nB1,P1,EU,2,-10.50\n' "$h" > "$dst/s04-negative-amount.csv"
printf '%s\nB1,P1,EU,2147483647,99999999999999.99\n' "$h" > "$dst/s05-very-large.csv"
printf '%s\nB1,P1,EU,2147483648,1.00\n' "$h" > "$dst/s06-int-overflow.csv"
printf '%s\nB1,P1,EU,1,0.125\nB2,P1,EU,1,0.135\nB3,P1,EU,3,0.105\n' "$h" > "$dst/s07-rounding-ties.csv"
printf '%s\nB1,P1,EU,1,1.123456789\n' "$h" > "$dst/s08-many-decimals.csv"
printf '%s\nB2,P2,US,1,4.00\nB1,P1,EU,2,10.50\nB3,P1,EU,3,15.75\n' "$h" > "$dst/s09-other-order.csv"
printf '%s\nB1,P1,Zürich,1,1.00\nB2,P1,東京,1,2.00\n' "$h" > "$dst/s10-unicode-region.csv"
printf '%s\r\nB1,P1,EU,1,1.00\r\n' "$h" > "$dst/s11-crlf.csv"
printf '%s\nB1,P1,EU,1,1.00' "$h" > "$dst/s12-no-final-newline.csv"
printf '%s\nB1,P1,EU,1\n' "$h" > "$dst/s13-missing-field.csv"
printf '%s\nB1,P1,EU,1,1.00,extra\n' "$h" > "$dst/s14-extra-field.csv"
printf '%s\nB1,P1,EU,1,abc\n' "$h" > "$dst/s15-bad-amount.csv"
printf '%s\n,P1,EU,1,1.00\n' "$h" > "$dst/s16-empty-orderid.csv"
printf '%s\nB1,P1,EU,1,1.00\nB1,P1,EU,1,1.00\n' "$h" > "$dst/s17-duplicate-order.csv"
printf '%s\nB1,P1, EU ,1, 1.00\n' "$h" > "$dst/s18-spaces.csv"
printf '\xef\xbb\xbf%s\nB1,P1,EU,1,1.00\n' "$h" > "$dst/s19-utf8-bom.csv"
printf '%s\nB1,P1,EU,1,1e2\n' "$h" > "$dst/s20-exponent.csv"
printf '%s\nB1,P1,EU,0,0\n' "$h" > "$dst/s21-zero.csv"
printf 'a,b,c\n1,2,3\n' > "$dst/s22-wrong-header.csv"
printf '%s\n"B1",P1,EU,1,1.00\n' "$h" > "$dst/s23-quoted.csv"
ls "$dst" | wc -l
