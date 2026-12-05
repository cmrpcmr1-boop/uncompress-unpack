package com.example;

import com.github.unidbg.AndroidEmulator;
import com.github.unidbg.Module;
import com.github.unidbg.linux.android.AndroidEmulatorBuilder;
import com.github.unidbg.linux.android.AndroidResolver;
import com.github.unidbg.linux.android.dvm.AbstractJni;
import com.github.unidbg.linux.android.dvm.DalvikModule;
import com.github.unidbg.linux.android.dvm.VM;
import com.github.unidbg.linux.android.dvm.BaseVM;
import com.github.unidbg.linux.android.dvm.DvmClass;
import com.github.unidbg.linux.android.dvm.DvmObject;
import com.github.unidbg.linux.android.dvm.StringObject;
import com.github.unidbg.linux.android.dvm.VaList;
import com.github.unidbg.linux.android.dvm.VarArg;
import com.github.unidbg.memory.Memory;

import java.io.File;

public class Jiagu64 extends AbstractJni {
    static String SO_PATH = "/data/app/com.cjtec.uncompress-1/lib/arm64/libjiagu.so";
    static String APK_PATH = "/data/app/~~X4sDO52sBtcPihkALnR9Yw==/com.cjtec.uncompress-EdtAy55zpgBf4jkvHrl-lA==/base.apk";
    static VM vmRef;
    static DvmObject<?> ctxRef;

    @Override
    public DvmObject<?> callStaticObjectMethodV(BaseVM vm, DvmClass dvmClass, String signature, VaList vaList) {
        System.out.println("[JNI-ST] " + signature);
        if ("com/stub/StubApp->getSoPath2()Ljava/lang/String;".equals(signature)) {
            return new StringObject(vm, SO_PATH);
        }
        if ("com/android/internal/os/BinderInternal->getContextObject()Landroid/os/IBinder;".equals(signature)) {
            return null;
        }
        if ("android/os/ServiceManagerNative->asInterface(Landroid/os/IBinder;)Landroid/os/IServiceManager;".equals(signature)) {
            return vm.resolveClass("android/os/ServiceManagerProxy").newObject(null);
        }
        if ("com/stub/StubApp->getAppContext()Landroid/content/Context;".equals(signature)) {
            if (ctxRef == null) ctxRef = vm.resolveClass("android/content/Context").newObject(null);
            return ctxRef;
        }
        if ("com/stub/StubApp->getDir()Ljava/lang/String;".equals(signature)) {
            return new StringObject(vm, "/data/user/0/com.cjtec.uncompress");
        }
        if ("android/os/SystemProperties->get(Ljava/lang/String;)Ljava/lang/String;".equals(signature)) {
            DvmObject<?> arg = vaList.getObjectArg(0);
            String key = arg == null ? "" : String.valueOf(arg.getValue());
            System.out.println("[SYSPROP] " + key);
            String val = "";
            if ("ro.build.version.sdk".equals(key)) val = "30";
            else if ("ro.product.cpu.abi".equals(key)) val = "arm64-v8a";
            else if ("ro.product.cpu.abi2".equals(key)) val = "armeabi-v7a";
            else if ("ro.product.cpu.abilist".equals(key)) val = "arm64-v8a,armeabi-v7a,armeabi";
            else if ("ro.kernel.qemu".equals(key)) val = "0";
            else if ("ro.debuggable".equals(key)) val = "0";
            else if ("ro.secure".equals(key)) val = "1";
            else if ("ro.build.version.release".equals(key)) val = "11";
            else if ("ro.product.model".equals(key)) val = "PKG110";
            else if ("ro.product.brand".equals(key)) val = "OnePlus";
            else if ("ro.build.characteristics".equals(key)) val = "nosdcard";
            else if ("ro.build.type".equals(key)) val = "user";
            return new StringObject(vm, val);
        }
        if ("java/lang/System->getProperty(Ljava/lang/String;)Ljava/lang/String;".equals(signature)) {
            DvmObject<?> arg = vaList.getObjectArg(0);
            String key = arg == null ? "" : String.valueOf(arg.getValue());
            System.out.println("[PROP] " + key);
            String val = "";
            if ("java.vm.version".equals(key)) val = "2.1.0";
            else if ("os.arch".equals(key)) val = "aarch64";
            else if ("java.vendor".equals(key)) val = "The Android Project";
            else if ("java.version".equals(key)) val = "0";
            else if ("user.dir".equals(key)) val = "/";
            else if ("java.io.tmpdir".equals(key)) val = "/data/local/tmp";
            return new StringObject(vm, val);
        }
        return super.callStaticObjectMethodV(vm, dvmClass, signature, vaList);
    }

    @Override
    public void setObjectField(BaseVM vm, DvmObject<?> dvmObject, String signature, DvmObject<?> value) {
        System.out.println("[SETF] " + signature);
        return;
    }

    @Override
    public DvmObject<?> getObjectField(BaseVM vm, DvmObject<?> dvmObject, String signature) {
        System.out.println("[OFIELD] " + signature);
        if ("android/content/Context->mOuterContext:Landroid/content/Context;".equals(signature)) return dvmObject;
        if ("android/content/Context->mPackageInfo:Landroid/app/LoadedApk;".equals(signature)) return vm.resolveClass("android/app/LoadedApk").newObject(null);
        if ("android/app/ActivityThread->mBoundApplication:Landroid/app/ActivityThread$AppBindData;".equals(signature)) return vm.resolveClass("android/app/ActivityThread$AppBindData").newObject(null);
        if ("android/app/ActivityThread$AppBindData->appInfo:Landroid/content/pm/ApplicationInfo;".equals(signature)) return vm.resolveClass("android/content/pm/ApplicationInfo").newObject(null);
        if ("android/app/ActivityThread$AppBindData->providers:Ljava/util/List;".equals(signature)) return vm.resolveClass("java/util/ArrayList").newObject(null);
        if (signature.endsWith("->sourceDir:Ljava/lang/String;") || signature.endsWith("->publicSourceDir:Ljava/lang/String;")) return new StringObject(vm, APK_PATH);
        if (signature.endsWith("->nativeLibraryDir:Ljava/lang/String;")) return new StringObject(vm, "/data/app/~~X4sDO52sBtcPihkALnR9Yw==/com.cjtec.uncompress-EdtAy55zpgBf4jkvHrl-lA==/lib/arm64");
        if (signature.endsWith("->dataDir:Ljava/lang/String;")) return new StringObject(vm, "/data/user/0/com.cjtec.uncompress");
        if (signature.endsWith("->packageName:Ljava/lang/String;")) return new StringObject(vm, "com.cjtec.uncompress");
        if (signature.endsWith("->splitSourceDirs:[Ljava/lang/String;")) return null;
        return null;
    }

    @Override
    public void callVoidMethodV(BaseVM vm, DvmObject<?> dvmObject, String signature, VaList vaList) {
        System.out.println("[JNI-VOID] " + signature);
        if ("android/app/ActivityThread->installContentProviders(Landroid/content/Context;Ljava/util/List;)V".equals(signature)) return;
        super.callVoidMethodV(vm, dvmObject, signature, vaList);
    }

    @Override
    public boolean callStaticBooleanMethodV(BaseVM vm, DvmClass dvmClass, String signature, VaList vaList) {
        System.out.println("[JNI-Z] " + signature);
        if ("android/os/Process->isIsolated()Z".equals(signature)) return false;
        return super.callStaticBooleanMethodV(vm, dvmClass, signature, vaList);
    }

    @Override
    public int getStaticIntField(BaseVM vm, DvmClass dvmClass, String signature) {
        System.out.println("[INTFIELD] " + signature);
        if ("android/os/Build$VERSION->SDK_INT:I".equals(signature)) return 30;
        if ("android/os/Build$VERSION->PREVIEW_SDK_INT:I".equals(signature)) return 0;
        return super.getStaticIntField(vm, dvmClass, signature);
    }

    @Override
    public DvmObject<?> getStaticObjectField(BaseVM vm, DvmClass dvmClass, String signature) {
        System.out.println("[FIELD] " + signature);
        switch (signature) {
            case "android/os/Build->MODEL:Ljava/lang/String;": return new StringObject(vm, "PKG110");
            case "android/os/Build->BRAND:Ljava/lang/String;": return new StringObject(vm, "OnePlus");
            case "android/os/Build->MANUFACTURER:Ljava/lang/String;": return new StringObject(vm, "OPPO");
            case "android/os/Build->DEVICE:Ljava/lang/String;": return new StringObject(vm, "PKG110");
            case "android/os/Build->PRODUCT:Ljava/lang/String;": return new StringObject(vm, "PKG110");
            case "android/os/Build->HARDWARE:Ljava/lang/String;": return new StringObject(vm, "qcom");
            case "android/os/Build->BOARD:Ljava/lang/String;": return new StringObject(vm, "sun");
            case "android/os/Build->ID:Ljava/lang/String;": return new StringObject(vm, "TP1A.220905.001");
            case "android/os/Build->TAGS:Ljava/lang/String;": return new StringObject(vm, "release-keys");
            case "android/os/Build->TYPE:Ljava/lang/String;": return new StringObject(vm, "user");
            case "android/os/Build->FINGERPRINT:Ljava/lang/String;": return new StringObject(vm, "OPPO/PKG110/OP5D5F:16/TP1A.220905.001/1:user/release-keys");
            case "android/os/Build->CPU_ABI:Ljava/lang/String;": return new StringObject(vm, "arm64-v8a");
            case "android/os/Build->CPU_ABI2:Ljava/lang/String;": return new StringObject(vm, "armeabi-v7a");
            case "android/os/Build->SERIAL:Ljava/lang/String;": return new StringObject(vm, "unknown");
            case "android/os/Build->DISPLAY:Ljava/lang/String;": return new StringObject(vm, "TP1A.220905.001");
            case "android/os/Build->HOST:Ljava/lang/String;": return new StringObject(vm, "localhost");
            case "android/os/Build->USER:Ljava/lang/String;": return new StringObject(vm, "builder");
            case "android/os/Build->BOOTLOADER:Ljava/lang/String;": return new StringObject(vm, "unknown");
            case "android/os/Build->RADIO:Ljava/lang/String;": return new StringObject(vm, "unknown");
            case "android/os/Build->VERSION.RELEASE:Ljava/lang/String;": return new StringObject(vm, "11");
        }
        return super.getStaticObjectField(vm, dvmClass, signature);
    }

    @Override
    public DvmObject<?> callObjectMethod(BaseVM vm, DvmObject<?> dvmObject, String signature, VarArg varArg) {
        System.out.println("[JNI-O] " + signature);
        if ("android/os/IServiceManager->getService(Ljava/lang/String;)Landroid/os/IBinder;".equals(signature)) return null;
        if ("android/os/ServiceManagerProxy->getService(Ljava/lang/String;)Landroid/os/IBinder;".equals(signature)) return null;
        if ("android/content/Context->getPackageName()Ljava/lang/String;".equals(signature)) return new StringObject(vm, "com.cjtec.uncompress");
        if ("android/content/Context->getPackageResourcePath()Ljava/lang/String;".equals(signature)) return new StringObject(vm, "/data/app/~~X4sDO52sBtcPihkALnR9Yw==/com.cjtec.uncompress-EdtAy55zpgBf4jkvHrl-lA==/base.apk");
        if ("android/content/Context->getPackageCodePath()Ljava/lang/String;".equals(signature)) return new StringObject(vm, "/data/app/~~X4sDO52sBtcPihkALnR9Yw==/com.cjtec.uncompress-EdtAy55zpgBf4jkvHrl-lA==/base.apk");
        if ("android/content/Context->getApplicationContext()Landroid/content/Context;".equals(signature)) return dvmObject;
        if ("android/content/Context->getApplicationInfo()Landroid/content/pm/ApplicationInfo;".equals(signature)) return vm.resolveClass("android/content/pm/ApplicationInfo").newObject(null);
        if ("android/content/Context->getPackageManager()Landroid/content/pm/PackageManager;".equals(signature)) return vm.resolveClass("android/content/pm/PackageManager").newObject(null);
        if ("android/content/Context->getAssets()Landroid/content/res/AssetManager;".equals(signature)) return vm.resolveClass("android/content/res/AssetManager").newObject(null);
        if ("android/content/Context->getClassLoader()Ljava/lang/ClassLoader;".equals(signature)) return vm.resolveClass("java/lang/ClassLoader").newObject(null);
        return super.callObjectMethod(vm, dvmObject, signature, varArg);
    }

    @Override
    public DvmObject<?> callObjectMethodV(BaseVM vm, DvmObject<?> dvmObject, String signature, VaList vaList) {
        System.out.println("[JNI-V] " + signature);
        if ("dalvik/system/DexFile->entries()Ljava/util/Enumeration;".equals(signature)) return vm.resolveClass("java/util/Enumeration").newObject(null);
        if ("android/content/Context->getPackageName()Ljava/lang/String;".equals(signature)) return new StringObject(vm, "com.cjtec.uncompress");
        if ("android/content/Context->getPackageResourcePath()Ljava/lang/String;".equals(signature)) return new StringObject(vm, "/data/app/~~X4sDO52sBtcPihkALnR9Yw==/com.cjtec.uncompress-EdtAy55zpgBf4jkvHrl-lA==/base.apk");
        if ("android/content/Context->getPackageCodePath()Ljava/lang/String;".equals(signature)) return new StringObject(vm, "/data/app/~~X4sDO52sBtcPihkALnR9Yw==/com.cjtec.uncompress-EdtAy55zpgBf4jkvHrl-lA==/base.apk");
        if ("android/content/Context->getApplicationContext()Landroid/content/Context;".equals(signature)) return dvmObject;
        if ("android/content/Context->getApplicationInfo()Landroid/content/pm/ApplicationInfo;".equals(signature)) return vm.resolveClass("android/content/pm/ApplicationInfo").newObject(null);
        if ("android/content/Context->getPackageManager()Landroid/content/pm/PackageManager;".equals(signature)) return vm.resolveClass("android/content/pm/PackageManager").newObject(null);
        if ("android/content/Context->getAssets()Landroid/content/res/AssetManager;".equals(signature)) return vm.resolveClass("android/content/res/AssetManager").newObject(null);
        if ("android/content/Context->getClassLoader()Ljava/lang/ClassLoader;".equals(signature)) return vm.resolveClass("java/lang/ClassLoader").newObject(null);
        if ("android/content/Context->getFilesDir()Ljava/io/File;".equals(signature)) return vm.resolveClass("java/io/File").newObject(null);
        if ("android/content/Context->getDataDir()Ljava/io/File;".equals(signature)) return vm.resolveClass("java/io/File").newObject(null);
        if ("android/content/Context->getCacheDir()Ljava/io/File;".equals(signature)) return vm.resolveClass("java/io/File").newObject(null);
        if ("android/content/Context->getCodeCacheDir()Ljava/io/File;".equals(signature)) return vm.resolveClass("java/io/File").newObject(null);
        if ("android/os/ServiceManagerProxy->getService(Ljava/lang/String;)Landroid/os/IBinder;".equals(signature)) {
            DvmObject<?> a = vaList.getObjectArg(0);
            System.out.println("[SVC] " + (a==null?"":a.getValue()));
            return null;
        }
        if ("android/os/IServiceManager->getService(Ljava/lang/String;)Landroid/os/IBinder;".equals(signature)) {
            DvmObject<?> a = vaList.getObjectArg(0);
            System.out.println("[SVC] " + (a==null?"":a.getValue()));
            return null;
        }
        return super.callObjectMethodV(vm, dvmObject, signature, vaList);
    }

    static void scanDex(AndroidEmulator emulator, String tag) {
        int found = 0;
        for (com.github.unidbg.memory.MemoryMap map : emulator.getMemory().getMemoryMap()) {
            long size = map.size;
            if (size <= 0 || size > 64L * 1024 * 1024) continue;
            byte[] b;
            try { b = emulator.getBackend().mem_read(map.base, size); } catch (Throwable t) { continue; }
            if (b == null) continue;
            int idx = 0;
            while (true) {
                idx = indexOf(b, "dex\n035".getBytes(), idx);
                if (idx < 0) break;
                found++;
                System.out.println("[DEX] " + tag + " at 0x" + Long.toHexString(map.base + idx) + " size=0x" + Long.toHexString(size));
                try {
                    java.io.File out = new java.io.File("out");
                    out.mkdirs();
                    java.nio.file.Files.write(new java.io.File(out, "classes_" + tag + "_" + Long.toHexString(map.base + idx) + ".dex").toPath(),
                            java.util.Arrays.copyOfRange(b, idx, (int) Math.min(b.length, idx + 19 * 1024 * 1024)));
                } catch (Throwable ignore) {}
                idx += 8;
            }
        }
        System.out.println("[SCAN] " + tag + " found=" + found);
    }

    static int indexOf(byte[] data, byte[] pat, int from) {
        outer:
        for (int i = from; i <= data.length - pat.length; i++) {
            for (int j = 0; j < pat.length; j++) if (data[i + j] != pat[j]) continue outer;
            return i;
        }
        return -1;
    }

    public static void main(String[] args) throws Exception {
        String apkPath = args.length > 0 ? args[0] : "target.apk";
        String soPath = args.length > 1 ? args[1] : "libjiagu_a64.so";
        File root = new File("rootfs");
        root.mkdirs();

        AndroidEmulator emulator = AndroidEmulatorBuilder.for64Bit()
                .setProcessName("com.cjtec.uncompress")
                .setRootDir(root)
                .build();
        Memory memory = emulator.getMemory();
        memory.setLibraryResolver(new AndroidResolver(23));

        VM vm = emulator.createDalvikVM(new File(apkPath));
        vm.setJni(new Jiagu64());
        vm.setVerbose(true);

        DalvikModule dm = vm.loadLibrary(new File(soPath), true);
        Module module = dm.getModule();
        System.out.println("[OK] module base=0x" + Long.toHexString(module.base)
                + " size=0x" + Long.toHexString(module.size));
        try {
            dm.callJNI_OnLoad(emulator);
            System.out.println("[OK] JNI_OnLoad returned");
        } catch (Throwable t) {
            System.out.println("[ERR] JNI_OnLoad: " + t);
            t.printStackTrace(System.out);
        }
        System.out.println("[DONE] JNI_OnLoad phase");
        try {
            byte[] mod = emulator.getBackend().mem_read(0x40000000L, 0x26c000L);
            java.io.File out = new java.io.File("out"); out.mkdirs();
            java.nio.file.Files.write(new java.io.File(out, "libjiagu_runtime.bin").toPath(), mod);
            System.out.println("[DUMP] runtime module " + mod.length + " bytes");
        } catch (Throwable t) { System.out.println("[DUMP-ERR] " + t); }
        scanDex(emulator, "after-onload");

        try {
            DvmClass stub = vm.resolveClass("com/stub/StubApp");
            try {
                long tbl = 0x40258158L;
                for (int i = 0; i < 1; i++) {
                    byte[] rec = emulator.getBackend().mem_read(tbl + i * 24L, 24);
                    long np = java.nio.ByteBuffer.wrap(rec).order(java.nio.ByteOrder.LITTLE_ENDIAN).getLong(0);
                    long sp = java.nio.ByteBuffer.wrap(rec).order(java.nio.ByteOrder.LITTLE_ENDIAN).getLong(8);
                    long fp = java.nio.ByteBuffer.wrap(rec).order(java.nio.ByteOrder.LITTLE_ENDIAN).getLong(16);
                    String nm = new String(emulator.getBackend().mem_read(np, 64)).split("\0")[0];
                    String sg = new String(emulator.getBackend().mem_read(sp, 128)).split("\0")[0];
                    System.out.println("[QH] " + nm + sg + " fn=0x" + Long.toHexString(fp));
                }
            } catch (Throwable t) { System.out.println("[QH-ERR] " + t); }
            try {
                java.lang.reflect.Field f = DvmClass.class.getDeclaredField("nativesMap");
                f.setAccessible(true);
                System.out.println("[NATIVES] " + f.get(stub));
            } catch (Throwable t) { System.out.println("[NATIVES-ERR] " + t); }
            DvmObject<?> app = vm.resolveClass("android/app/Application").newObject(null);
            System.out.println("[CALL] interface5");
            stub.callStaticJniMethod(emulator, "interface5(Landroid/app/Application;)V", app);
            System.out.println("[OK] interface5 returned");
            DvmObject<?> ctx = vm.resolveClass("android/content/Context").newObject(null);
            try {
                System.out.println("[CALL] interface7");
                stub.callStaticJniMethod(emulator, "interface7(Landroid/app/Application;Landroid/content/Context;)Z", app, ctx);
                System.out.println("[OK] interface7 returned");
            } catch (Throwable t) { System.out.println("[ERR] interface7: " + t); t.printStackTrace(System.out); }
            try {
                DvmClass qh = vm.resolveClass("com/tianyu/util/QHClassLoader");
                DvmObject<?> qhObj = qh.newObject(null);
                System.out.println("[CALL] QH.interface23");
                qhObj.callJniMethod(emulator, "interface23(Ljava/lang/String;)V", "com.cjtec.uncompress.App");
                System.out.println("[OK] QH.interface23 returned");
                DvmClass dfc = vm.resolveClass("dalvik/system/DexFile");
                DvmObject<?> df = dfc.newObject(null);
                System.out.println("[CALL] interface12");
                DvmObject<?> en = stub.callStaticJniMethodObject(emulator, "interface12(Ldalvik/system/DexFile;)Ljava/util/Enumeration;", df);
                System.out.println("[OK] interface12 => " + en);
            } catch (Throwable t) { System.out.println("[ERR] QH.interface23: " + t); }
            try {
                System.out.println("[CALL] interface8");
                stub.callStaticJniMethod(emulator, "interface8(Landroid/app/Application;Landroid/content/Context;)Z", app, ctx);
                System.out.println("[OK] interface8 returned");
            } catch (Throwable t) { System.out.println("[ERR] interface8: " + t); t.printStackTrace(System.out); }
        } catch (Throwable t) {
            System.out.println("[ERR] interface5: " + t);
            t.printStackTrace(System.out);
        }
        scanDex(emulator, "after-interface5");
        System.out.println("[DONE]");
    }
}
