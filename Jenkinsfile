pipeline {
    agent {
        label 'maven'
    }

    options {
        skipDefaultCheckout(true)
    }

    environment {
        EXPECTED_VERSION = '1.0.3'
        ARTIFACTORY_BASE_URL = 'http://172.31.16.126:8082/artifactory'
        ARTIFACTORY_REPOSITORY = 'swiftbook-releases-local'
        MAVEN_SETTINGS = '/var/lib/jenkins/.m2/settings.xml'
    }

    stages {
        stage('Checkout') {
            steps {
                checkout scm
            }
        }

        stage('Build, Test and Publish') {
            steps {
                withCredentials([
                    usernamePassword(
                        credentialsId: 'artifactory-jenkins',
                        usernameVariable: 'ARTIFACTORY_USERNAME',
                        passwordVariable: 'ARTIFACTORY_PASSWORD'
                    )
                ]) {
                    sh '''
                        set -eu
                        set +x

                        umask 0022
                        chmod 644 pom.xml

                        echo "Building and testing SwiftBook..."
                        mvn -B -s "$MAVEN_SETTINGS" clean deploy

                        echo "Checking generated WAR..."
                        test -s target/swiftbook-portal.war

                        unzip -p target/swiftbook-portal.war \
                            META-INF/maven/com.swiftbook/swiftbook-portal/pom.properties \
                            | grep -Fx "version=${EXPECTED_VERSION}"

                        echo "Local WAR checksum:"
                        sha256sum target/swiftbook-portal.war

                        echo "Maven build, tests and publication completed."
                    '''
                }
            }
        }

        stage('Verify Artifactory Publication') {
            steps {
                withCredentials([
                    usernamePassword(
                        credentialsId: 'artifactory-jenkins',
                        usernameVariable: 'ARTIFACTORY_USERNAME',
                        passwordVariable: 'ARTIFACTORY_PASSWORD'
                    )
                ]) {
                    sh '''
                        set -eu
                        set +x

                        ARTIFACT_PATH="com/swiftbook/swiftbook-portal/${EXPECTED_VERSION}/swiftbook-portal-${EXPECTED_VERSION}.war"
                        POM_PATH="com/swiftbook/swiftbook-portal/${EXPECTED_VERSION}/swiftbook-portal-${EXPECTED_VERSION}.pom"

                        TEMP_DIR=$(mktemp -d)
                        trap 'rm -rf "$TEMP_DIR"' EXIT

                        echo "Downloading published WAR for verification..."

                        curl -fsS \
                            --user "$ARTIFACTORY_USERNAME:$ARTIFACTORY_PASSWORD" \
                            "$ARTIFACTORY_BASE_URL/$ARTIFACTORY_REPOSITORY/$ARTIFACT_PATH" \
                            -o "$TEMP_DIR/swiftbook-portal.war"

                        echo "Downloading published Maven POM..."

                        curl -fsS \
                            --user "$ARTIFACTORY_USERNAME:$ARTIFACTORY_PASSWORD" \
                            "$ARTIFACTORY_BASE_URL/$ARTIFACTORY_REPOSITORY/$POM_PATH" \
                            -o "$TEMP_DIR/swiftbook-portal.pom"

                        LOCAL_SHA=$(sha256sum target/swiftbook-portal.war | awk '{print $1}')
                        REMOTE_SHA=$(sha256sum "$TEMP_DIR/swiftbook-portal.war" | awk '{print $1}')

                        echo "Local SHA-256:  $LOCAL_SHA"
                        echo "Remote SHA-256: $REMOTE_SHA"

                        if [ "$LOCAL_SHA" != "$REMOTE_SHA" ]; then
                            echo "ERROR: Published WAR checksum does not match."
                            exit 1
                        fi

                        grep -Fq '<groupId>com.swiftbook</groupId>' "$TEMP_DIR/swiftbook-portal.pom"
                        grep -Fq '<artifactId>swiftbook-portal</artifactId>' "$TEMP_DIR/swiftbook-portal.pom"
                        grep -Fq "<version>${EXPECTED_VERSION}</version>" "$TEMP_DIR/swiftbook-portal.pom"

                        echo "SUCCESS: Published WAR checksum and Maven coordinates verified."
                    '''
                }
            }
        }
    }

    post {
        success {
            echo 'SwiftBook build, tests, Artifactory publication and verification successful!'
        }

        failure {
            echo 'SwiftBook pipeline failed. Check the Jenkins console output.'
        }

        aborted {
            echo 'SwiftBook pipeline was aborted.'
        }
    }
}
