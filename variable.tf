variable "pass" {
  description = "pass  fro my vm 'web-vm' "
  type = string
  sensitive = true
}
variable "location" {
    description = "location i will use almost to every resource in my project"
    type = string 
    default = "denmarkeast"
  
}