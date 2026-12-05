/// Memotong token agar aman ditampilkan di log/UI (maksimal 12 karakter awal).
String maskToken(String token) =>
    token.length > 12 ? '${token.substring(0, 12)}...' : token;

