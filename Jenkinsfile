pipeline {
    agent {
        label 'maven'
    }

    options {
        skipDefaultCheckout(true)
    }

    environment {
        EXPECTED_VERSION = '1.0.7'
        ARTIFACTORY_BASE_URL = 'http://172.31.16.126:8082/artifactory'
        ARTIFACTORY_REPOSITORY = 'swiftbook-releases-local'
        MAVEN_SETTINGS = '/var/lib/jenkins/.m2/settings.xml'
        TOMCAT_URL = 'http://127.0.0.1:8180/swiftbook-portal/'
        DOCKER_IMAGE = 'swiftbook-portal'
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

                        echo "Maven build and publication completed."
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

        stage('Build Docker Image') {
            steps {
                sh '''
                    set -eu

                    echo "Checking Dockerfile and WAR..."

                    test -s Dockerfile
                    test -s .dockerignore
                    test -s target/swiftbook-portal.war

                    echo "Building SwiftBook Docker image..."

                    docker build \
                        --pull=false \
                        -t "${DOCKER_IMAGE}:${EXPECTED_VERSION}" \
                        .

                    echo "Verifying Docker image..."

                    docker image inspect \
                        "${DOCKER_IMAGE}:${EXPECTED_VERSION}" \
                        --format 'Image ID: {{.Id}}'

                    echo "SUCCESS: Docker image built."
                '''
            }
        }

        stage('Deploy to Tomcat') {
            steps {
                sh '''
                    set -eu

                    echo "Deploying SwiftBook ${EXPECTED_VERSION} to Tomcat..."

                    sudo -n /usr/local/sbin/deploy-swiftbook.sh \
                        /var/lib/jenkins/workspace/SwiftBook-CI-CD/target/swiftbook-portal.war

                    echo "Checking application response..."

                    ATTEMPTS=0
                    until curl -fsS -o /dev/null "$TOMCAT_URL"; do
                        ATTEMPTS=$((ATTEMPTS + 1))

                        if [ "$ATTEMPTS" -ge 30 ]; then
                            echo "ERROR: SwiftBook did not become available."
                            exit 1
                        fi

                        sleep 2
                    done

                    echo "SUCCESS: SwiftBook is responding on Tomcat."
                    curl -sS -o /dev/null -w 'HTTP status: %{http_code}\\n' "$TOMCAT_URL"
                '''
            }
        }
    }

    post {
        success {
            echo 'SwiftBook build, publication, verification, Docker image build and Tomcat deployment successful!'
        }

        failure {
            echo 'SwiftBook pipeline failed. Check the Jenkins console output.'
        }

        aborted {
            echo 'SwiftBook pipeline was aborted.'
        }
    }
}
