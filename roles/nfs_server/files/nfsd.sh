#!/bin/bash

trap "stop; exit 0;" SIGTERM SIGINT

stop()
{
  echo "SIGTERM caught, terminating NFS process(es)..."
  /usr/sbin/exportfs -uav
  /usr/sbin/rpc.nfsd 0
  echo "Terminated."
  exit
}

if [ ! -f /etc/exports ] || [ ! -s /etc/exports ]; then
  echo "FATAL: /etc/exports does not exist or is empty."
  echo "Please provide the configuration by mounting a file to /etc/exports"
  exit 1
fi

echo "Configuration file /etc/exports found. Proceeding with service startup."

# =============================================================================


set -uo pipefail
IFS=$'\n\t'

while true; do
  pid=$(pidof rpc.mountd)

  while [ -z "$pid" ]; do
    echo "---"
    echo "Displaying provided /etc/exports contents:"
    cat /etc/exports
    echo "---"

    echo "Starting rpcbind..."
    /sbin/rpcbind -w
    echo "Starting NFS kernel daemon..."
    /usr/sbin/rpc.nfsd --debug 8 --no-udp --no-nfs-version 3
    echo "Exporting File System based on provided /etc/exports..."
    if /usr/sbin/exportfs -rv; then
      /usr/sbin/exportfs
    else
      echo "Export validation failed, exiting..."
      exit 1
    fi
    echo "Starting Mountd in the background..."
    /usr/sbin/rpc.mountd --debug all --no-udp --no-nfs-version 3

    pid=$(pidof rpc.mountd)

    if [ -z "$pid" ]; then
      echo "Startup of NFS failed, sleeping for 2s, then retrying..."
      sleep 2
    fi
  done

  echo "Startup successful. Monitoring NFS processes."
  break
done

while true; do
  pid=$(pidof rpc.mountd)
  if [ -z "$pid" ]; then
    echo "NFS has failed, exiting, so Docker can restart the container..."
    break
  fi
  sleep 5
done

exit 1
