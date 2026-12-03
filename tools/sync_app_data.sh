#!/bin/sh
# Copy the open data files into the app bundle resources.
set -e
cd "$(dirname "$0")/.."
cp data/points.geojson DaiynBol/Resources/Data/points.geojson
cp data/map_layers.json DaiynBol/Resources/Data/map_layers.json
echo "synced app data"
