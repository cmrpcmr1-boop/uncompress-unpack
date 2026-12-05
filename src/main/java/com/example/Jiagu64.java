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
import com.github.unidbg.memory.Memory;

import java.io.File;

public class Jiagu64 extends AbstractJni {
    static String SO_PATH = "/data/app/com.cjtec.uncompress-1/lib/arm64/libjiagu.so";

    @Override
    public DvmObject<?> callStaticObjectMethodV(BaseVM vm, DvmClass dvmClass, String signature, VaList vaList) {
        System.out.println("[JNI-ST] " + signature);
        if ("com/stub/StubApp->getSoPath2()Ljava/lang/String;".equals(signature)) {
            return new StringObject(vm, SO_PATH);
        }
        if ("com/stub/StubApp->getDir()Ljava/lang/String;".equals(signature)) {
            return new StringObject(vm, "/data/user/0/com.cjtec.uncompress");
        }
        return super.callStaticObjectMethodV(vm, dvmClass, signature, vaList);
    }

    @Override
    public DvmObject<?> callObjectMethodV(BaseVM vm, DvmObject<?> dvmObject, String signature, VaList vaList) {
        System.out.println("[JNI-V] " + signature);
        return super.callObjectMethodV(vm, dvmObject, signature, vaList);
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
        System.out.println("[DONE]");
    }
}
