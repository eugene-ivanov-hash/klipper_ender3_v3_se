## Klippy host image for the Ender 3 V3 SE display fork.
##
## Drop-in replacement for mkuf/klipper:latest as used by prind: same /opt
## layout, venv path, user, entrypoint and default command. Built from this
## repo's own source (no git clone), so it always matches the checked-out ref.
##
## Build:  docker build --target run --build-arg VERSION=$(git describe --tags) -t klipper-e3v3se .
FROM python:3.11-bookworm AS build

RUN apt-get update \
 && apt-get install -y --no-install-recommends cmake \
 && apt-get clean && rm -rf /var/lib/apt/lists/*

WORKDIR /opt
RUN python -m venv venv \
 && venv/bin/pip install --no-cache-dir numpy

# Copy the klipper source from this repo (see .dockerignore for exclusions)
COPY . klipper

ARG VERSION=e3v3se
RUN echo -n "${VERSION}" > klipper/klippy/.version \
 && venv/bin/pip install --no-cache-dir -r klipper/scripts/klippy-requirements.txt \
 && venv/bin/python -m compileall -q klipper/klippy \
 && venv/bin/python klipper/klippy/chelper/__init__.py


## Klippy runtime image
##
FROM python:3.11-slim-bookworm AS run

WORKDIR /opt
RUN groupadd klipper --gid 1000 \
 && useradd klipper --uid 1000 --gid klipper \
 && usermod klipper --append --groups dialout \
 && usermod klipper --append --groups tty \
 && mkdir -p printer_data/run printer_data/gcodes printer_data/logs printer_data/config \
 && chown -R klipper:klipper /opt

COPY --chown=klipper:klipper --from=build /opt/klipper ./klipper
COPY --chown=klipper:klipper --from=build /opt/venv ./venv

USER klipper
VOLUME ["/opt/printer_data/run", "/opt/printer_data/gcodes", "/opt/printer_data/logs", "/opt/printer_data/config"]
ENTRYPOINT ["/opt/venv/bin/python", "klipper/klippy/klippy.py"]
CMD ["-I", "printer_data/run/klipper.tty", "-a", "printer_data/run/klipper.sock", "printer_data/config/printer.cfg"]
