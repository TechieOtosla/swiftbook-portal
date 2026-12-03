FROM tomcat:10.1-jdk17-temurin

COPY target/swiftbook-portal.war /usr/local/tomcat/webapps/swiftbook-portal.war
