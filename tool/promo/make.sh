#!/bin/sh
# Makes the social videos and pictures. Give part of a name to make only that video.
set -e
cd "$(dirname "$0")/../.."
PROMO="$1" flutter test --no-pub tool/promo/promo_test.dart
