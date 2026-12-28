#!/usr/bin/env bash
# Lighter snapshot: fewer columns/rows
ps -eo pid,pcpu,comm --sort=-pcpu | head -n 7
