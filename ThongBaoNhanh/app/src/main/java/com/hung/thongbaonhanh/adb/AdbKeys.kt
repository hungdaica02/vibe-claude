package com.hung.thongbaonhanh.adb

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import org.bouncycastle.asn1.x500.X500Name
import org.bouncycastle.cert.jcajce.JcaX509CertificateConverter
import org.bouncycastle.cert.jcajce.JcaX509v3CertificateBuilder
import org.bouncycastle.operator.jcajce.JcaContentSignerBuilder
import java.io.File
import java.math.BigInteger
import java.security.KeyFactory
import java.security.KeyPairGenerator
import java.security.KeyStore
import java.security.PrivateKey
import java.security.SecureRandom
import java.security.cert.Certificate
import java.security.cert.CertificateFactory
import java.security.spec.PKCS8EncodedKeySpec
import java.util.Date
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/**
 * Khoa ghep noi ADB (RSA 2048) + chung chi tu ky.
 * Khoa rieng duoc ma hoa bang khoa AES nam trong Android Keystore (khong xuat ra duoc),
 * luu trong thu muc rieng cua app. Khong bao gio ghi vao log.
 */
class AdbKeys(private val ctx: Context) {
    private val dir = File(ctx.filesDir, "adbkey").apply { mkdirs() }
    private val keyFile = File(dir, "key.enc")
    private val certFile = File(dir, "cert.der")

    lateinit var privateKey: PrivateKey; private set
    lateinit var certificate: Certificate; private set

    fun load() {
        if (keyFile.exists() && certFile.exists()) {
            runCatching {
                val pkcs8 = decrypt(keyFile.readBytes())
                privateKey = KeyFactory.getInstance("RSA").generatePrivate(PKCS8EncodedKeySpec(pkcs8))
                certificate = CertificateFactory.getInstance("X.509").generateCertificate(certFile.inputStream())
                return
            }
        }
        generate()
    }

    private fun generate() {
        val kpg = KeyPairGenerator.getInstance("RSA")
        kpg.initialize(2048, SecureRandom())
        val kp = kpg.generateKeyPair()
        val name = X500Name("CN=ThongBaoNhanh")
        val now = System.currentTimeMillis()
        val builder = JcaX509v3CertificateBuilder(
            name, BigInteger(64, SecureRandom()), Date(now - 86_400_000L), Date(now + 3650L * 86_400_000L), name, kp.public,
        )
        val signer = JcaContentSignerBuilder("SHA256withRSA").build(kp.private)
        val cert = JcaX509CertificateConverter().getCertificate(builder.build(signer))
        keyFile.writeBytes(encrypt(kp.private.encoded))
        certFile.writeBytes(cert.encoded)
        privateKey = kp.private
        certificate = cert
    }

    private fun aesKey(): SecretKey {
        val ks = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (ks.getKey(ALIAS, null) as? SecretKey)?.let { return it }
        val kg = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
        kg.init(
            KeyGenParameterSpec.Builder(ALIAS, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setKeySize(256)
                .build(),
        )
        return kg.generateKey()
    }

    private fun encrypt(data: ByteArray): ByteArray {
        val c = Cipher.getInstance("AES/GCM/NoPadding")
        c.init(Cipher.ENCRYPT_MODE, aesKey())
        return byteArrayOf(c.iv.size.toByte()) + c.iv + c.doFinal(data)
    }

    private fun decrypt(blob: ByteArray): ByteArray {
        val ivLen = blob[0].toInt()
        val c = Cipher.getInstance("AES/GCM/NoPadding")
        c.init(Cipher.DECRYPT_MODE, aesKey(), GCMParameterSpec(128, blob, 1, ivLen))
        return c.doFinal(blob, 1 + ivLen, blob.size - 1 - ivLen)
    }

    companion object { private const val ALIAS = "tbn_adb_wrap" }
}
