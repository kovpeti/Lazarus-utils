#!/bin/sh
# Build the demo with lazbuild.  Requires Lazarus + the BGRABitmap package.
set -e
lazbuild demo.lpi
echo "Built ./demo  -- run it with:  ./demo  or  ./demo clRed"
