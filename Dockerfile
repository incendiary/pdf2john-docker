# Use an existing docker image which has Perl already installed
# Pinned to 5.40.2-slim — update intentionally when upgrading Perl
FROM perl:5.44.0-slim

# Set the working directory in the container
WORKDIR /app

# Copy the required Perl libraries from your local system to the Docker image
COPY lib /app/lib

# Copy your Perl script to the Docker image
COPY ./pdf2john.pl /app/

# Licence and third-party notices travel with the image
LABEL org.opencontainers.image.licenses="LicenseRef-PolyForm-Noncommercial-1.0.0 AND (Artistic-1.0-Perl OR GPL-1.0-or-later)"
COPY LICENSE THIRD-PARTY-NOTICES /app/
COPY licences /app/licences

# Change permissions on the script to make it executable, and make everything
# readable by the unprivileged user whatever the checkout's umask
RUN chmod -R a+rX /app && chmod a+x /app/pdf2john.pl

# Run as an unprivileged user (nobody)
USER 65534:65534

# Set the command that will be executed when Docker runs your container
CMD ["/app/pdf2john.pl", "/mount/target/target.pdf"]
