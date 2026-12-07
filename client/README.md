# Client frontend

`pc_cast_qml.py` imports `cast_backend` from the same directory or `PYTHONPATH`.

The protocol backend is deliberately not part of this public repository. It
contains the channel/confirm/Express details and is kept in the separate
private `hyperconnect-protocol` repository.

Authorized reviewers can request read-only access to that repository and place
`cast_backend.py` here. The UI is intentionally decoupled so that the public
repository does not disclose the private protocol implementation.
