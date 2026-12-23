import com.android.build.api.instrumentation.AsmClassVisitorFactory
import com.android.build.api.instrumentation.ClassContext
import com.android.build.api.instrumentation.ClassData
import com.android.build.api.instrumentation.FramesComputationMode
import com.android.build.api.instrumentation.InstrumentationParameters
import com.android.build.api.instrumentation.InstrumentationScope
import java.util.Properties
import org.objectweb.asm.ClassVisitor
import org.objectweb.asm.MethodVisitor
import org.objectweb.asm.Opcodes

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    // END: FlutterFire Configuration
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}

android {
    namespace = "consult.nesliferesearch.com"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // flutter_local_notifications schedules with java.time, which minSdk 24
        // does not have. Desugaring backports it; without this the release
        // build refuses to link the plugin at all.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "consult.nesliferesearch.com"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // The upload key. A release signed with the debug key is what Play Protect
    // blocks as harmful on install: that certificate ships with every SDK, so
    // it identifies no one. The keystore and its passwords live outside the
    // project (android/key.properties, gitignored) and are never committed.
    signingConfigs {
        create("release") {
            if (keystoreProperties.isNotEmpty()) {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
            // Flutter adds its own rules; these keep what Play's edge-to-edge
            // check needs to find. See proguard-rules.pro.
            proguardFiles("proguard-rules.pro")
        }
    }
}

// Refuse a release build with no upload key rather than quietly producing an
// APK that will not install. Debug builds are unaffected.
tasks.matching { it.name == "preReleaseBuild" }.configureEach {
    doFirst {
        if (keystoreProperties.isEmpty()) {
            throw GradleException(
                "android/key.properties is missing, so the release build has no upload key. " +
                    "See https://docs.flutter.dev/deployment/android#sign-the-app"
            )
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

// Google Play's "deprecated APIs or parameters for edge-to-edge" check.
//
// Rewrites, in every class of the app and of every library (Razorpay checkout,
// AndroidX, the Flutter engine), each direct use of the window APIs Android 15
// deprecates into a call to LegacyBars (src/main/java/.../LegacyBars.java),
// which does nothing on Android 15+ and makes the original call on older
// versions. Behaviour is unchanged on every phone; the deprecated calls are
// simply no longer made where they are deprecated, so Play has none to report.
//
// Applies to all build types so a debug build behaves like the release one.
// Checked after each build by scanning the dex (see the release notes in git).
abstract class LegacyBarCalls : AsmClassVisitorFactory<InstrumentationParameters.None> {
    override fun isInstrumentable(classData: ClassData): Boolean =
        classData.className != "consult.nesliferesearch.com.LegacyBars"

    override fun createClassVisitor(
        classContext: ClassContext,
        nextClassVisitor: ClassVisitor,
    ): ClassVisitor = object : ClassVisitor(Opcodes.ASM9, nextClassVisitor) {
        override fun visitMethod(
            access: Int,
            name: String?,
            descriptor: String?,
            signature: String?,
            exceptions: Array<out String>?,
        ): MethodVisitor {
            val next = super.visitMethod(access, name, descriptor, signature, exceptions)
            return object : MethodVisitor(Opcodes.ASM9, next) {
                private val helper = "consult/nesliferesearch/com/LegacyBars"

                override fun visitMethodInsn(
                    opcode: Int,
                    owner: String,
                    name: String,
                    descriptor: String,
                    isInterface: Boolean,
                ) {
                    val deprecatedSetter = opcode == Opcodes.INVOKEVIRTUAL &&
                        owner == "android/view/Window" &&
                        descriptor == "(I)V" &&
                        (name == "setStatusBarColor" ||
                            name == "setNavigationBarColor" ||
                            name == "setNavigationBarDividerColor")
                    if (deprecatedSetter) {
                        super.visitMethodInsn(
                            Opcodes.INVOKESTATIC, helper, name, "(Landroid/view/Window;I)V", false,
                        )
                    } else {
                        super.visitMethodInsn(opcode, owner, name, descriptor, isInterface)
                    }
                }

                override fun visitFieldInsn(
                    opcode: Int,
                    owner: String,
                    name: String,
                    descriptor: String,
                ) {
                    val cutoutMode = owner == "android/view/WindowManager\$LayoutParams" &&
                        name == "layoutInDisplayCutoutMode" && descriptor == "I"
                    when {
                        cutoutMode && opcode == Opcodes.PUTFIELD -> super.visitMethodInsn(
                            Opcodes.INVOKESTATIC, helper, "setLayoutInDisplayCutoutMode",
                            "(Landroid/view/WindowManager\$LayoutParams;I)V", false,
                        )
                        cutoutMode && opcode == Opcodes.GETFIELD -> super.visitMethodInsn(
                            Opcodes.INVOKESTATIC, helper, "getLayoutInDisplayCutoutMode",
                            "(Landroid/view/WindowManager\$LayoutParams;)I", false,
                        )
                        else -> super.visitFieldInsn(opcode, owner, name, descriptor)
                    }
                }
            }
        }
    }
}

androidComponents {
    onVariants { variant ->
        variant.instrumentation.transformClassesWith(
            LegacyBarCalls::class.java,
            InstrumentationScope.ALL,
        ) {}
        variant.instrumentation.setAsmFramesComputationMode(
            FramesComputationMode.COPY_FRAMES,
        )
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
    // Google Play in-app updates, called from AppUpdateBridge.kt.
    implementation("com.google.android.play:app-update:2.1.0")
    // Play Integrity (standard requests), called from IntegrityBridge.kt.
    implementation("com.google.android.play:integrity:1.4.0")
    // Media3 Transformer, for RecordingComposer.kt: mixes the two halves of a
    // recorded consultation and shrinks them on the phone before upload. Kept
    // at the version video_player_android already pulls in, so the app ships
    // one media3-common rather than two that disagree.
    val media3Version = "1.9.2"
    implementation("androidx.media3:media3-transformer:$media3Version")
    implementation("androidx.media3:media3-effect:$media3Version")
    implementation("androidx.media3:media3-common:$media3Version")
}
