/// Live score share server: native builds host a read-only local
/// web page; web builds report unsupported (a browser cannot listen).
library;

export 'score_share_server_web.dart'
    if (dart.library.io) 'score_share_server_io.dart';
