#!/bin/bash
# DB のユーザー一覧とパスワードハッシュ確認
export PGPASSWORD='<REDACTED_DB_PASSWORD>'

echo "=== Users in DB ==="
psql -h 10.1.2.5 -U libraryuser -d librarydb -c "SELECT username, LEFT(password_hash, 30) as hash_prefix FROM users ORDER BY username LIMIT 10;"

echo
echo "=== Test BCrypt for user01 ==="
# Java で BCrypt 確認
cat > /tmp/BCryptTest.java << 'JAVAEOF'
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
public class BCryptTest {
    public static void main(String[] args) {
        BCryptPasswordEncoder enc = new BCryptPasswordEncoder(12);
        String hash = enc.encode("Password@123");
        System.out.println("Hash: " + hash);
        System.out.println("Matches: " + enc.matches("Password@123", hash));
    }
}
JAVAEOF

echo DONE
