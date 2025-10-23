We will be creating a complete, robust web application infrastructure on AWS, it will have a secure and highly available network with a custom VPC spanning two public subnets in differnet availability zones. Inside this network, two EC2 instances will be configured with a userdata script which sets them up as web servers. They will both have security groups to allow web traffic via port 80 and port 22 for ssh. For reliability and to distribute user traffic, a load balancer will be placed in front of the instances to allow a single stable point of access to your application.

**Prerequisites:**\
AWS CLI\
Terraform\
VSCode (terraform plugin) - helps with auto completion

**STEPS:**\
Every Terraform project begins by declaring a **provider**. The provider is the plugin that allows Terraform to communicate with a specific platform's API, such as a cloud provider, in this case, AWS.

https://registry.terraform.io/providers/hashicorp/aws/latest/docs

```yaml
terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
      version = "6.17.0"
    }
  }
}

provider "aws" {
  # Configuration options
}
```

Create a new file in your project folder named `provider.tf` and paste the code above into it.

Inside the `provider "aws"` block, we need to specify which AWS region Terraform will use to create our infrastructure. Let's add the London region: `region = "eu-west-2"`.

Next, we need to initialise Terraform. Open your terminal in the project folder and run the command `terraform init`. This command downloads the necessary AWS provider plugin. It will also create a `.terraform` directory and a lock file in your project, which you can safely ignore.

![alt text](images/img-1.png)

Next, create a new file named `main.tf`. It's best practice in Terraform to separate different parts of your configuration into different `.tf` files for better organisation. In this file, we will define our primary AWS resource: a VPC.

To understand the components of a VPC, it’s helpful to see how it's created in the AWS console first. We will be replicating that manual setup, but entirely as code. For specific details on the VPC resource, the official Terraform documentation is an excellent reference.

Let's begin by defining an `aws_vpc` resource in our `main.tf` file. This will create a VPC with a CIDR range of 10.0.0.0/16

https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc

```yaml
resource "aws_vpc" "main" {
  cidr_block = "10.0.0.0/16"
}
```

Before we carry on with this, lets talk about variables

They allow us to make our code more flexible and reusable. Instead of hardcoding values like a VPC's CIDR block directly into our resource, we can define them as variables. This makes it easy to change values without altering the main code.

We can do this by creating a variables.tf file and declaring the variable and then referencing it on our main.tf. 

![alt](images/img-2.png)

Now lets update the main.tf to use this variable, we do this by using this syntax `var.cidr`, Now terraform knows that the value is 10.0.0.0/16.

![alt](images/img-3.png)

Now lets create public subnets for our VPC, you can look at the documentation to replicate (it makes for good learning practice). Also have a look at the AWS console when making a subnet as it gives you a guide on what arguments you need to use for your terraform.

When you are creating the subnet you need to connect it to the VPC ID, to do this we will be getting the resource name and the name we gave it followed by `.id`. We need to also provide a CIDR range for the subnet, it has to be a smaller range than the VPC you selected. There are also two arguments that we can use with this subnet resource, one is the availability zone, this lets us choose which `availability_zone = "eu-west-2a"` we want it in and also `map_public_ip_on_launch = true`, this lets the subnet become public and gives us an IP address to work with when an instance is created in this subnet.

Some arguments like VPC_ID are required and others can be optional but to make sure you have everything as you want you use some optional ones just like I have.

We are also going to duplicate this as we want to have two subnets, but we will change the name as we cant have the same name for the subnets also change the availability zone to `eu-west-2b`, also change the CIDR block so it lives in a different subnet.

![alt](images/img-4.png)

Now we need to add an internet gateway to actually allow an internet connection to our VPC, additionally route tables to be able to direct traffic.  Just like we did for subnet the internet gateway will have the VPC_ID.

![alt](images/img-5.png)

Next, we will create a Route Table with a rule that directs all outbound traffic (`0.0.0.0/0`) from our subnet to the Internet Gateway. This rule serves as the default route to the internet.

The final step will be to create a route table association. This is how the subnets and the route table will link together. **This will be how resources inside the subnet are given their specific instructions for sending traffic to any destination outside of the VPC, like the public internet.** 

We will be duplicating the RTA for both subnets as we want both to connect to the internet

![alt](images/img-6.png)

Now lets use `terraform validate` to check what we created is valid, after we will use `terraform plan` that shows us a preview of what is to be created. Check through it to understand whats happening.

![alt](images/img-7.png)

Now to apply and make it appear in our AWS, we will run `terraform apply` then enter ‘yes’.

![alt](images/img-8.png)

![alt](images/img-9.png)

Now lets go on the next step of our project, we will be making security groups for our load balancer and our EC2 instances, inbound (ingress) and outbound (egress) rules will be created just like when we do on AWS console. We will be allowing ssh and http and for outbound accepting anything. 

![alt](images/img-10.png)

![alt](images/img-11.png)

Now we have our security groups created, lets create our EC2 instances inside the subnets we created. To get the AMI, it is region dependent, when you go to select an AMI in AWS → EC2, you will be displayed an AMI ID based on your selection, you can copy that and add it on your resource EC2 code, this will be the same with the instance type.

Lets also place the EC2 instance in the security group and subnet that we created using their IDs, something to note is that `vpc_security_group_ids` is in [ ], because you can have more than one security group as lists, while `subnet_id` you can only have one to an EC2 instance.

One more thing we will be adding is a `user_data` argument, this script will run when the instance is created, its purpose is to set up a basic web server. We will have two different websites in our two instances to prove that the load balancer does switch when we refresh. (the code can be found in my github)

![alt](images/img-12.png)

Now lets run this, its always a good idea to `terraform validate`to make sure everything is fine then do `terraform plan` and `terraform apply`. 

![alt](images/img-13.png)

You should be seeing instances on AWS, click on an instance and go to security tab and you'll also see the security groups created

![alt](images/img-14.png)

To test that the userdata script works and that the pages work, we can use the instances public IP addresses to view the pages, both should bring different results. (ignore the unathorised)

![alt](images/img-15.png)

![alt](images/img-16.png)

Now finally lets create the Load Balancer. We will be provisioning an ALB using a resource named `aws_lb`. It’ll act like the public entry point for our web application. Its job is to receive incoming traffic and distribute it across our EC2 instances to ensure high availability and reliability

`internal = false` makes our load balancer public (Internet-facing), so it can be accessed by users from the outside world, `load_balancer_type = "application"` - We are specifically creating an Application Load Balancer, which is designed to handle HTTP and HTTPS traffic. We have attached the security group we made earlier and also placing it into both our public subnets allows it to be highly available and route traffic to instances in either zone.

![alt](images/img-17.png)

Now that we have created the ALB, we need to create a “pool” for our instances to live in, this is known as a “Target Group”. It simply tells the load balancer to send traffic to the instances in this pool using port 80 and HTTP protocol, the `health_check` that you see is important as it’ll constantly look at “/” (essentially our home page), and if its ‘healthy’ it sends traffic to it, otherwise the ALB will stop sending traffic to it. Finally, we will use `aws_lb_target_group_attachment` resource and this connects it to our target group and is what places it in the pool allowing for balance between the two to happen.

![alt](images/img-18.png)

![alt](images/img-19.png)

Finally the listener is our “front door”, we are letting our ALB listen for public Internet traffic on port 80, and the `default_action` is telling our listener what to do with the traffic which is to forward it to the target group we created.

![alt](images/img-20.png)

I want to talk about something called `output.tf`, this is something that will give us the link for the ALB DNS in the terminal. An `output.tf` file is the perfect way to display important information back to the user after your infrastructure is created. To easily find our new Load Balancer's public address, we can use an **output block**. This tells Terraform to print a specific value to the terminal after it finishes running `terraform apply`. 

As best practice we will create a new file called output.tf and in this we will paste the following code, we will give the output a name `load_balancer_dns` and the value of this is what will retrieve the dns_name, which is essentially the value. You can also run `terraform output` at any time to retrieve this value.

![alt](images/img-21.png)

It can take some time to build a load balancer so be patient, once it has been built, you can also go on AWS console to check that your instances are healthy, the link in the terminal should direct you to the webpage you created and on refresh you should see each one of them appearing.

![alt](images/img-22.png)

![alt](images/img-23.png)

**TIPS:**

Make sure to do `terraform destroy` after you are done with the project because there will be charges, so this ensures everything that has been created is deleted.

Make sure if you do decide to upload this on your GitHub that you do not upload any `.tfstate` file as this contains sensitive information about your infrastructure

The best practice is to add the state file to your `.gitignore` file immediately.

1. Create a file in your project's root directory named `.gitignore` (or open the existing one).
2. Add the following lines to it:
    
    ```yaml
    # Ignore Terraform state files
    terraform.tfstate
    terraform.tfstate.backup
    *.tfstate
    *.tfstate.*
    ```
    

This tells Git to ignore these files so you can never accidentally commit them. For team projects, the state file is stored securely and remotely using a **Terraform Backend**, like an encrypted S3 bucket.