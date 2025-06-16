allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory = rootProject.layout.buildDirectory.dir("../../build").get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}

// Add Kotlin DSL compatible namespace fix
subprojects {
    plugins.withId("com.android.library") {
        project.extensions.findByType<com.android.build.gradle.LibraryExtension>()?.let { extension ->
            if (extension.namespace == null) {
                extension.namespace = project.group.toString()
            }
        }
    }
    
    plugins.withId("com.android.application") {
        project.extensions.findByType<com.android.build.gradle.AppExtension>()?.let { extension ->
            if (extension.namespace == null) {
                extension.namespace = project.group.toString()
            }
        }
    }
}

subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}