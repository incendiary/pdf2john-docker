# Use an existing docker image which has Perl already installed
# Pinned to 5.40.2-slim — update intentionally when upgrading Perl
FROM perl:5.40.2-slim

# Set the working directory in the container
WORKDIR /app

# Copy the required Perl libraries from your local system to the Docker image
COPY lib /app/lib

# Copy your Perl script to the Docker image
COPY ./pdf2john.pl /app/

# Change permissions on the script to make it executable
RUN chmod +x /app/pdf2john.pl

# Set the command that will be executed when Docker runs your container
CMD ["/app/pdf2john.pl", "/mount/target/target.pdf"]
